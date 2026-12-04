package com.abadonael.nikspiano.midi;

import android.Manifest;
import android.annotation.SuppressLint;
import android.app.Activity;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothManager;
import android.bluetooth.le.BluetoothLeScanner;
import android.bluetooth.le.ScanCallback;
import android.bluetooth.le.ScanFilter;
import android.bluetooth.le.ScanRecord;
import android.bluetooth.le.ScanResult;
import android.bluetooth.le.ScanSettings;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.pm.PackageManager;
import android.location.LocationManager;
import android.media.midi.MidiDevice;
import android.media.midi.MidiDeviceInfo;
import android.media.midi.MidiManager;
import android.media.midi.MidiOutputPort;
import android.media.midi.MidiReceiver;
import android.net.Uri;
import android.os.Bundle;
import android.os.Build;
import android.os.Handler;
import android.os.HandlerThread;
import android.os.Looper;
import android.os.ParcelUuid;
import android.provider.Settings;
import android.util.Log;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.Closeable;
import java.io.IOException;
import java.util.Arrays;
import java.util.HashSet;
import java.util.Iterator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

// Permissions are checked before use and can also be revoked while a request is in flight.
@SuppressLint("MissingPermission")
public final class BluetoothMidiPlugin extends GodotPlugin {
    private static final String NAME = "NiksBluetoothMidi";
    private static final int MIDI_PERMISSIONS = 3716;
    private static final long SCAN_MS = 12_000;
    private static final long CONNECT_MS = 18_000;
    private static final ParcelUuid BLE_MIDI =
            ParcelUuid.fromString("03B80E5A-EDE8-4B33-A751-6CE34EC4C700");
    private static final List<ScanFilter> MIDI_FILTERS = Arrays.asList(
            new ScanFilter.Builder().setServiceUuid(BLE_MIDI).build(),
            new ScanFilter.Builder().setServiceData(BLE_MIDI, new byte[0]).build());

    private final HandlerThread thread = new HandlerThread(NAME);
    private final Handler main = new Handler(Looper.getMainLooper());
    private final Handler worker;
    private final Map<String, Candidate> candidates = new LinkedHashMap<>();

    private Activity activity;
    private MidiManager midi;
    private BluetoothAdapter adapter;
    private volatile boolean supported;
    private volatile boolean destroyed;
    private volatile String permission = "required";
    private volatile String state = "unsupported";
    private volatile String devices = "[]";
    private volatile int activeSession;
    // All scan, connection and discovery state below belongs to the worker.
    private boolean foreground;
    private boolean serviceActive;
    private int nextId;
    private int nextSession;
    private MidiManager.DeviceCallback midiObserver;
    private BroadcastReceiver bluetoothObserver;
    private Scan activeScan;
    private Connection connection;
    private Reconnect reconnect;

    public BluetoothMidiPlugin(Godot godot) {
        super(godot);
        thread.start();
        worker = new Handler(thread.getLooper());
    }

    @Override public String getPluginName() { return NAME; }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> signals = new HashSet<>();
        signals.add(new SignalInfo("devices_changed", String.class));
        signals.add(new SignalInfo("permission_changed", String.class));
        signals.add(new SignalInfo("scan_changed", Boolean.class));
        signals.add(new SignalInfo("connection_changed", String.class, String.class, String.class,
                Integer.class, String.class));
        signals.add(new SignalInfo("reconnect_finished", Integer.class, String.class, Integer.class));
        signals.add(new SignalInfo("device_disconnected", String.class));
        signals.add(new SignalInfo("recoverable_error", String.class));
        signals.add(new SignalInfo("midi_message", Integer.class, Integer.class, Integer.class,
                Long.class, Long.class, Integer.class));
        return signals;
    }

    @Override
    public android.view.View onMainCreate(Activity host) {
        activity = host;
        BluetoothManager bluetooth = host.getSystemService(BluetoothManager.class);
        adapter = bluetooth == null ? null : bluetooth.getAdapter();
        midi = host.getSystemService(MidiManager.class);
        PackageManager features = host.getPackageManager();
        supported = adapter != null && midi != null
                && features.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)
                && features.hasSystemFeature(PackageManager.FEATURE_MIDI);
        return null;
    }

    @Override public void onMainResume() {
        worker.post(() -> {
            foreground = true;
            activate();
        });
    }

    @Override public void onMainPause() {
        worker.post(() -> {
            foreground = false;
            deactivate("background");
        });
    }

    @Override public void onGodotTerminating() { shutdown(); }
    @Override public void onMainDestroy() { shutdown(); }

    private synchronized void shutdown() {
        if (destroyed) {
            return;
        }
        destroyed = true;
        worker.post(() -> {
            deactivate(null);
            thread.quitSafely();
        });
    }

    @UsedByGodot public boolean is_supported() { return supported; }
    @UsedByGodot public String get_permission_status() { return permission; }
    @UsedByGodot public String get_available_devices() { return devices; }
    @UsedByGodot public String get_connection_status() { return state; }
    @UsedByGodot public int get_active_session() { return activeSession; }
    @UsedByGodot public long get_monotonic_time_ns() { return System.nanoTime(); }

    @UsedByGodot public void activate_service() {
        worker.post(() -> {
            serviceActive = true;
            activate();
        });
    }

    @UsedByGodot public void start_scan() { worker.post(this::beginScan); }
    @UsedByGodot public void stop_scan() { worker.post(() -> endScan(true)); }
    @UsedByGodot public void connect_device(String id) { worker.post(() -> connectDevice(id)); }
    @UsedByGodot public void reconnect_device(String identity, int request) {
        worker.post(() -> reconnectDevice(identity, request));
    }
    @UsedByGodot public void disconnect_device() {
        worker.post(() -> {
            endScan(false);
            closeConnection(null);
            finishReconnect("cancelled");
            activate();
        });
    }

    @UsedByGodot public void request_permissions() {
        main.post(() -> {
            if (supported && !destroyed && !hasPermissions()) {
                activity.requestPermissions(requiredPermissions(), MIDI_PERMISSIONS);
            } else {
                worker.post(this::activate);
            }
        });
    }

    @UsedByGodot public void open_app_settings() {
        main.post(() -> {
            if (!destroyed) {
                activity.startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        Uri.fromParts("package", activity.getPackageName(), null)));
            }
        });
    }

    @Override
    public void onMainRequestPermissionsResult(int code, String[] permissions, int[] grants) {
        if (code == MIDI_PERMISSIONS) {
            worker.post(() -> {
                permission = hasPermissions() ? "granted" : "denied";
                activate();
            });
        }
    }

    private String[] requiredPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            return new String[]{Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT};
        }
        return new String[]{Manifest.permission.ACCESS_FINE_LOCATION};
    }

    private boolean hasPermissions() {
        if (activity == null) {
            return false;
        }
        for (String required : requiredPermissions()) {
            if (activity.checkSelfPermission(required) != PackageManager.PERMISSION_GRANTED) {
                return false;
            }
        }
        return true;
    }

    private boolean available() {
        return !destroyed && foreground && serviceActive && supported;
    }

    private void activate() {
        if (!available()) {
            if (serviceActive && !supported) {
                setState("unsupported");
            }
            return;
        }
        permission = hasPermissions() ? "granted" : ("required".equals(permission) ? "required" : "denied");
        send("permission_changed", permission);
        if (!"granted".equals(permission)) {
            deactivate("permission");
            setState("permission");
            return;
        }
        try {
            registerObservers();
            if (connection == null && reconnect == null) {
                setState(adapter.isEnabled() ? "idle" : "bluetooth_off");
            }
            refreshDevices();
        } catch (RuntimeException failure) {
            logFailure("discovery_failed", failure);
            if (!hasPermissions()) {
                deactivate("permission");
                permission = "denied";
                send("permission_changed", permission);
                setState("permission");
            } else {
                send("recoverable_error", "discovery_failed");
            }
        }
    }

    private void deactivate(String reason) {
        endScan(false);
        closeConnection(reason);
        finishReconnect("permission".equals(reason) ? "permission_denied" : "cancelled");
        if (midiObserver != null) {
            MidiManager.DeviceCallback observer = midiObserver;
            midiObserver = null;
            try {
                midi.unregisterDeviceCallback(observer);
            } catch (RuntimeException failure) {
                logFailure("unregister_midi", failure);
            }
        }
        if (bluetoothObserver != null) {
            BroadcastReceiver observer = bluetoothObserver;
            bluetoothObserver = null;
            try {
                activity.unregisterReceiver(observer);
            } catch (RuntimeException failure) {
                logFailure("unregister_bluetooth", failure);
            }
        }
        candidates.clear();
        publishDevices();
    }

    private void registerObservers() {
        if (midiObserver == null) {
            MidiManager.DeviceCallback observer = new MidiManager.DeviceCallback() {
                @Override public void onDeviceAdded(MidiDeviceInfo info) {
                    if (midiObserver == this) {
                        refreshFromObserver(null);
                    }
                }

                @Override public void onDeviceRemoved(MidiDeviceInfo info) {
                    if (midiObserver != this) {
                        return;
                    }
                    refreshFromObserver(info);
                }
            };
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                midi.registerDeviceCallback(MidiManager.TRANSPORT_MIDI_BYTE_STREAM,
                        command -> worker.post(command), observer);
            } else {
                midi.registerDeviceCallback(observer, worker);
            }
            midiObserver = observer;
        }
        if (bluetoothObserver == null) {
            BroadcastReceiver observer = new BroadcastReceiver() {
                @Override public void onReceive(Context context, Intent intent) {
                    if (bluetoothObserver == this && intent != null) {
                        bluetoothChanged(intent);
                    }
                }
            };
            IntentFilter filter = new IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED);
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                // Bluetooth broadcasts can originate from a privileged app outside the system UID.
                activity.registerReceiver(observer, filter, null, worker, Context.RECEIVER_EXPORTED);
            } else {
                activity.registerReceiver(observer, filter, null, worker);
            }
            bluetoothObserver = observer;
        }
    }

    private void bluetoothChanged(Intent intent) {
        if (BluetoothAdapter.ACTION_STATE_CHANGED.equals(intent.getAction())) {
            int bluetoothState = intent.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR);
            if (bluetoothState == BluetoothAdapter.STATE_TURNING_OFF || bluetoothState == BluetoothAdapter.STATE_OFF) {
                try {
                    if (adapter.isEnabled()) {
                        return;
                    }
                } catch (RuntimeException failure) {
                    logFailure("bluetooth_state", failure);
                }
                endScan(false);
                if (connection != null && "connected".equals(state)) {
                    closeConnection("bluetooth_off");
                } else {
                    closeConnection(null);
                }
                candidates.clear();
                setState("bluetooth_off");
                finishReconnect("bluetooth_off");
            } else if (bluetoothState == BluetoothAdapter.STATE_ON) {
                activate();
            }
        }
    }

    private void refreshFromObserver(MidiDeviceInfo removed) {
        if (!available()) {
            return;
        }
        if (!hasPermissions()) {
            activate();
            return;
        }
        try {
            refreshDevices();
            // A delayed removal is actionable only if this session's device is gone now.
            if (removed != null && connection != null && "connected".equals(state)
                    && removed.getId() == connection.resources.androidId()
                    && candidates.values().stream().noneMatch(candidate -> candidate.exposed != null
                            && candidate.exposed.getId() == removed.getId())) {
                connection.target.advertised = false;
                closeConnection("device_lost");
            }
            tryReconnect();
        } catch (RuntimeException failure) {
            operationFailed("discovery_failed", failure);
        }
    }

    private void refreshDevices() {
        MidiDeviceInfo[] legacyDevices = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
                ? null : midi.getDevices();
        Iterable<MidiDeviceInfo> availableDevices = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
                ? midi.getDevicesForTransport(MidiManager.TRANSPORT_MIDI_BYTE_STREAM)
                : Arrays.asList(legacyDevices == null ? new MidiDeviceInfo[0] : legacyDevices);
        if (availableDevices == null) {
            return;
        }
        for (Candidate candidate : candidates.values()) {
            candidate.exposed = null;
            candidate.exposedName = null;
        }
        for (MidiDeviceInfo info : availableDevices) {
            if (info == null || info.getId() < 0 || info.getType() != MidiDeviceInfo.TYPE_BLUETOOTH
                    || info.getOutputPortCount() <= 0) {
                continue;
            }
            Bundle properties = info.getProperties();
            BluetoothDevice bluetooth = bluetoothDevice(properties);
            String identity = identityOf(bluetooth);
            String key = identity.isEmpty() ? "android:" + info.getId() : identity;
            Candidate candidate = candidate(key, bluetooth, identity);
            candidate.exposed = info;
            candidate.exposedName = properties == null ? null : properties.getString(MidiDeviceInfo.PROPERTY_NAME);
        }
        Iterator<Candidate> iterator = candidates.values().iterator();
        while (iterator.hasNext()) {
            Candidate candidate = iterator.next();
            if (!candidate.advertised && candidate.exposed == null
                    && (connection == null || connection.target != candidate)) {
                iterator.remove();
            }
        }
        publishDevices();
    }

    private static BluetoothDevice bluetoothDevice(Bundle properties) {
        Object value = properties == null ? null : properties.get(MidiDeviceInfo.PROPERTY_BLUETOOTH_DEVICE);
        return value instanceof BluetoothDevice ? (BluetoothDevice) value : null;
    }

    private static String identityOf(BluetoothDevice bluetooth) {
        String address = bluetooth == null ? null : bluetooth.getAddress();
        return address != null && BluetoothAdapter.checkBluetoothAddress(address)
                && !"00:00:00:00:00:00".equals(address) && !"02:00:00:00:00:00".equals(address)
                && !"FF:FF:FF:FF:FF:FF".equals(address) ? address : "";
    }

    private Candidate candidate(String key, BluetoothDevice bluetooth, String identity) {
        Candidate existing = candidates.get(key);
        if (existing != null) {
            return existing;
        }
        Candidate created = new Candidate("midi-" + ++nextId, bluetooth, identity);
        candidates.put(key, created);
        return created;
    }

    private void publishDevices() {
        JSONArray array = new JSONArray();
        for (Candidate candidate : candidates.values()) {
            String deviceState = connection != null && connection.target == candidate ? state : "available";
            try {
                array.put(new JSONObject().put("id", candidate.id).put("name", candidate.name())
                        .put("transport", "Bluetooth").put("state", deviceState)
                        .put("identity", candidate.identity));
            } catch (JSONException impossible) {
                throw new IllegalStateException(impossible);
            }
        }
        String snapshot = array.toString();
        if (!snapshot.equals(devices)) {
            devices = snapshot;
            send("devices_changed", snapshot);
        }
    }

    private void beginScan() {
        if (!available() || connection != null || activeScan != null) {
            return;
        }
        if (!hasPermissions()) {
            activate();
            return;
        }
        try {
            if (!adapter.isEnabled()) {
                failScan("bluetooth_off");
                return;
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && !legacyLocationEnabled()) {
                failScan("location_off");
                return;
            }
            BluetoothLeScanner scanner = adapter.getBluetoothLeScanner();
            if (scanner == null) {
                failScan("scan_failed");
                return;
            }
            if (reconnect == null) {
                candidates.clear();
                setState("idle");
                refreshDevices();
            }
            Scan scan = new Scan(scanner);
            activeScan = scan;
            scanner.startScan(MIDI_FILTERS, new ScanSettings.Builder()
                    .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build(), scan);
            worker.postDelayed(scan.timeout, SCAN_MS);
            send("scan_changed", true);
        } catch (RuntimeException failure) {
            operationFailed("scan_failed", failure);
        }
    }

    private boolean legacyLocationEnabled() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            LocationManager location = activity.getSystemService(LocationManager.class);
            return location != null && location.isLocationEnabled();
        }
        return Settings.Secure.getInt(activity.getContentResolver(), Settings.Secure.LOCATION_MODE,
                Settings.Secure.LOCATION_MODE_OFF) != Settings.Secure.LOCATION_MODE_OFF;
    }

    private void endScan(boolean reportEmpty) {
        Scan scan = activeScan;
        if (scan == null) {
            return;
        }
        activeScan = null;
        worker.removeCallbacks(scan.timeout);
        try {
            scan.scanner.stopScan(scan);
        } catch (RuntimeException failure) {
            // Android may already have stopped scanning when Bluetooth or permission was lost.
            logFailure("stop_scan", failure);
        }
        send("scan_changed", false);
        if (reportEmpty && reconnect != null) {
            failConnection(candidates.isEmpty() ? "device_unavailable" : "manual_selection");
        } else if (reportEmpty && candidates.isEmpty()) {
            send("recoverable_error", "no_devices");
        }
    }

    private void failScan(String reason) {
        endScan(false);
        if (reconnect != null) {
            failConnection(reason);
        } else {
            if ("bluetooth_off".equals(reason)) {
                setState("bluetooth_off");
            }
            send("recoverable_error", reason);
        }
    }

    private final class Scan extends ScanCallback {
        final BluetoothLeScanner scanner;
        final Runnable timeout = () -> {
            if (activeScan == this) {
                if (!hasPermissions()) {
                    activate();
                } else {
                    endScan(true);
                }
            }
        };

        Scan(BluetoothLeScanner scanner) { this.scanner = scanner; }

        @Override public void onScanResult(int callbackType, ScanResult result) {
            worker.post(() -> {
                if (activeScan != this || !available() || result == null) {
                    return;
                }
                if (!hasPermissions()) {
                    activate();
                    return;
                }
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !result.isConnectable()) {
                        return;
                    }
                    BluetoothDevice bluetooth = result.getDevice();
                    String identity = identityOf(bluetooth);
                    if (identity.isEmpty()) {
                        return;
                    }
                    Candidate candidate = candidate(identity, bluetooth, identity);
                    candidate.advertised = true;
                    ScanRecord record = result.getScanRecord();
                    if (record != null && record.getDeviceName() != null) {
                        candidate.advertisedName = record.getDeviceName();
                    }
                    publishDevices();
                    tryReconnect();
                } catch (RuntimeException failure) {
                    operationFailed("scan_failed", failure);
                }
            });
        }

        @Override public void onScanFailed(int code) {
            worker.post(() -> {
                if (activeScan == this) {
                    if (!hasPermissions()) {
                        activate();
                    } else {
                        failScan("scan_failed:" + code);
                    }
                }
            });
        }
    }

    private void connectDevice(String id) {
        if (!available() || connection != null || reconnect != null) {
            return;
        }
        if (!hasPermissions()) {
            activate();
            return;
        }
        for (Candidate candidate : candidates.values()) {
            if (candidate.id.equals(id)) {
                openCandidate(candidate);
                return;
            }
        }
        send("recoverable_error", "device_missing");
    }

    private void reconnectDevice(String identity, int request) {
        if (reconnect != null || (connection != null && !"connected".equals(state))) {
            send("reconnect_finished", request, "busy", 0);
            return;
        }
        if (!available()) {
            send("reconnect_finished", request, "unavailable", 0);
            return;
        }
        if (!hasPermissions()) {
            activate();
            send("reconnect_finished", request, "permission_denied", 0);
            return;
        }
        if (connection != null) {
            if (!identity.isEmpty() && identity.equals(connection.identity)) {
                send("reconnect_finished", request, "", activeSession);
            } else {
                send("reconnect_finished", request, "busy", 0);
            }
            return;
        }
        if (identity.isEmpty()) {
            send("reconnect_finished", request, "manual_selection", 0);
            return;
        }
        reconnect = new Reconnect(identity, request);
        endScan(false);
        try {
            if (!adapter.isEnabled()) {
                failConnection("bluetooth_off");
                return;
            }
            // An Android-exposed device takes priority over cached advertisements.
            candidates.clear();
            refreshDevices();
            setState("connecting");
            if (!tryReconnect()) {
                beginScan();
            }
        } catch (RuntimeException failure) {
            operationFailed("discovery_failed", failure);
        }
    }

    private boolean tryReconnect() {
        if (reconnect == null || connection != null) {
            return false;
        }
        // Android may resolve a bonded address. An address that rotates must be selected manually.
        Candidate target = candidates.get(reconnect.identity());
        if (target == null || (!target.advertised && target.exposed == null)) {
            return false;
        }
        openCandidate(target);
        return true;
    }

    private void openCandidate(Candidate selected) {
        endScan(false);
        Connection attempt = new Connection(selected);
        connection = attempt;
        setState("connecting");
        worker.postDelayed(attempt.timeout, CONNECT_MS);
        try {
            if (!adapter.isEnabled()) {
                failConnection("bluetooth_off");
                return;
            }
            MidiManager.OnDeviceOpenedListener listener = device -> {
                if (!worker.post(() -> deviceOpened(attempt, device))) {
                    close(device);
                }
            };
            if (selected.exposed != null) {
                midi.openDevice(selected.exposed, listener, main);
            } else if (selected.bluetooth != null && selected.advertised) {
                midi.openBluetoothDevice(selected.bluetooth, listener, main);
            } else {
                failConnection("device_missing");
            }
        } catch (RuntimeException failure) {
            operationFailed("open_failed", failure);
        }
    }

    private void deviceOpened(Connection attempt, MidiDevice device) {
        if (connection != attempt || !available()) {
            attempt.resources.close();
            attempt.resources.opened(device, attempt.platform);
            return;
        }
        if (!attempt.resources.isPending()) {
            attempt.resources.opened(device, attempt.platform);
            return;
        }
        try {
            if (!hasPermissions()) {
                attempt.resources.close();
                attempt.resources.opened(device, attempt.platform);
                activate();
                return;
            }
            if (!adapter.isEnabled()) {
                attempt.resources.close();
                attempt.resources.opened(device, attempt.platform);
                failConnection("bluetooth_off");
                return;
            }
            switch (attempt.resources.opened(device, attempt.platform)) {
                case CONNECTED:
                    worker.removeCallbacks(attempt.timeout);
                    activeSession = attempt.session;
                    setState("connected");
                    finishReconnect("");
                    break;
                case METADATA_MISSING:
                    failConnection("metadata_missing");
                    break;
                case NO_OUTPUT:
                    failConnection("no_output");
                    break;
                case OPEN_FAILED:
                    failConnection("open_failed");
                    break;
                case IGNORED:
                    break;
            }
        } catch (RuntimeException failure) {
            attempt.resources.close();
            attempt.resources.opened(device, attempt.platform);
            operationFailed("open_failed", failure);
        }
    }

    private void failConnection(String reason) {
        endScan(false);
        releaseConnection();
        setState("bluetooth_off".equals(reason) ? "bluetooth_off" : "error");
        Log.w(NAME, reason);
        send("recoverable_error", reason);
        finishReconnect(reason);
    }

    private void finishReconnect(String reason) {
        Reconnect finished = reconnect;
        reconnect = null;
        if (finished != null) {
            send("reconnect_finished", finished.request(), reason, reason.isEmpty() ? activeSession : 0);
            if ("connecting".equals(state) && connection == null) {
                setState("idle");
            }
        }
    }

    private void closeConnection(String reason) {
        if (connection == null) {
            return;
        }
        releaseConnection();
        setState(reason == null ? "idle" : "lost");
        if (reason != null) {
            send("device_disconnected", reason);
        }
    }

    private void releaseConnection() {
        Connection closing = connection;
        if (closing == null) {
            return;
        }
        connection = null;
        activeSession = 0;
        worker.removeCallbacks(closing.timeout);
        closing.resources.close();
        candidates.values().removeIf(candidate -> !candidate.advertised && candidate.exposed == null);
    }

    private void operationFailed(String reason, RuntimeException failure) {
        logFailure(reason, failure);
        if (!hasPermissions()) {
            activate();
        } else if (reconnect != null || (connection != null && "connecting".equals(state))) {
            failConnection(failure instanceof SecurityException ? "permission_denied" : reason);
        } else {
            failScan(failure instanceof SecurityException ? "permission_denied" : reason);
        }
    }

    private static void logFailure(String reason, Exception failure) {
        Log.w(NAME, reason + " (" + failure.getClass().getSimpleName() + ")");
    }

    private static void close(Closeable resource) {
        if (resource != null) {
            try {
                resource.close();
            } catch (IOException | RuntimeException failure) {
                logFailure("close_midi_resource", failure);
            }
        }
    }

    private void setState(String value) {
        state = value;
        Candidate target = connection == null ? null : connection.target;
        send("connection_changed", value, target == null ? "" : target.id,
                target == null ? "" : target.name(), activeSession,
                "connected".equals(value) && connection != null ? connection.identity : "");
        publishDevices();
    }

    private void send(String signal, Object... args) {
        if (!destroyed) {
            // GodotPlugin.emitSignal schedules delivery on the Godot render thread.
            emitSignal(signal, args);
        }
    }

    private static final class Candidate {
        final String id;
        final BluetoothDevice bluetooth;
        final String identity;
        String advertisedName;
        String exposedName;
        boolean advertised;
        MidiDeviceInfo exposed;

        Candidate(String id, BluetoothDevice bluetooth, String identity) {
            this.id = id;
            this.bluetooth = bluetooth;
            this.identity = identity;
        }

        String name() {
            if (advertisedName != null && !advertisedName.trim().isEmpty()) {
                return advertisedName;
            }
            return exposedName == null || exposedName.trim().isEmpty() ? "Bluetooth MIDI" : exposedName;
        }
    }

    private record Reconnect(String identity, int request) {}

    private final class Connection {
        final Candidate target;
        String identity;
        final int session = ++nextSession;
        final MidiOpenAttempt<MidiDevice, MidiOutputPort> resources =
                new MidiOpenAttempt<>(BluetoothMidiPlugin::close);
        final Runnable timeout = () -> {
            if (connection == this && resources.isPending()) {
                failConnection("connect_timeout");
            }
        };
        final MidiOpenAttempt.Platform<MidiDevice, MidiOutputPort> platform =
                new MidiOpenAttempt.Platform<>() {
                    @Override public MidiOpenAttempt.Metadata inspect(MidiDevice device) {
                        MidiDeviceInfo info = device.getInfo();
                        if (info == null || info.getId() < 0) {
                            return null;
                        }
                        if (identity.isEmpty()) {
                            identity = identityOf(bluetoothDevice(info.getProperties()));
                        }
                        MidiDeviceInfo.PortInfo[] ports = info.getPorts();
                        int[] outputs = ports == null ? new int[0] : Arrays.stream(ports)
                                .filter(port -> port != null && port.getType() == MidiDeviceInfo.PortInfo.TYPE_OUTPUT)
                                .mapToInt(MidiDeviceInfo.PortInfo::getPortNumber)
                                .filter(number -> number >= 0 && number < info.getOutputPortCount())
                                .toArray();
                        return new MidiOpenAttempt.Metadata(info.getId(), outputs);
                    }

                    @Override public MidiOutputPort openOutput(MidiDevice device, int number) {
                        return device.openOutputPort(number);
                    }

                    @Override public void attach(MidiOutputPort port) {
                        port.connect(receiver);
                    }
                };
        final MidiReceiver receiver = new MidiReceiver() {
            private MidiStreamParser parser = newParser();

            private MidiStreamParser newParser() {
                return new MidiStreamParser((status, data1, data2, timestamp) -> {
                    long received = System.nanoTime();
                    worker.post(() -> {
                        if (connection == Connection.this && "connected".equals(state)) {
                            BluetoothMidiPlugin.this.send("midi_message",
                                    status, data1, data2, timestamp, received, session);
                        }
                    });
                });
            }

            @Override public void onSend(byte[] bytes, int offset, int count, long timestamp) {
                parser.receive(bytes, offset, count, timestamp == 0 ? System.nanoTime() : timestamp);
            }

            @Override public void onFlush() {
                parser = newParser();
            }
        };

        Connection(Candidate target) {
            this.target = target;
            identity = target.identity;
        }
    }
}
