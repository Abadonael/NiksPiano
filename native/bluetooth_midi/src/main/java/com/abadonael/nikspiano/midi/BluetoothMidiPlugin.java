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
        signals.add(new SignalInfo("connection_changed", String.class, String.class, String.class, Integer.class));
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
    @UsedByGodot public void disconnect_device() {
        worker.post(() -> {
            closeConnection(null);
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
            if (connection == null) {
                setState(adapter.isEnabled() ? "idle" : "bluetooth_off");
            }
            refreshDevices();
        } catch (RuntimeException failure) {
            operationFailed("discovery_failed", failure);
        }
    }

    private void deactivate(String reason) {
        endScan(false);
        closeConnection(reason);
        if (midiObserver != null) {
            MidiManager.DeviceCallback observer = midiObserver;
            midiObserver = null;
            midi.unregisterDeviceCallback(observer);
        }
        if (bluetoothObserver != null) {
            activity.unregisterReceiver(bluetoothObserver);
            bluetoothObserver = null;
        }
        candidates.clear();
        publishDevices();
    }

    private void registerObservers() {
        if (midiObserver == null) {
            MidiManager.DeviceCallback observer = new MidiManager.DeviceCallback() {
                @Override public void onDeviceAdded(MidiDeviceInfo info) {
                    if (midiObserver == this) {
                        refreshDevices();
                    }
                }

                @Override public void onDeviceRemoved(MidiDeviceInfo info) {
                    if (midiObserver != this) {
                        return;
                    }
                    if (connection != null && connection.androidId == info.getId()) {
                        closeConnection("device_lost");
                    }
                    refreshDevices();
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
                    if (bluetoothObserver == this) {
                        bluetoothChanged(intent);
                    }
                }
            };
            IntentFilter filter = new IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED);
            filter.addAction(BluetoothDevice.ACTION_ACL_DISCONNECTED);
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
                endScan(false);
                boolean hadConnection = connection != null;
                closeConnection("bluetooth_off");
                if (!hadConnection && !"lost".equals(state)) {
                    setState("bluetooth_off");
                }
                candidates.clear();
                publishDevices();
            } else if (bluetoothState == BluetoothAdapter.STATE_ON) {
                activate();
            }
        } else if (connection != null && connection.target.bluetooth != null
                && intent.getIntExtra(BluetoothDevice.EXTRA_TRANSPORT, BluetoothDevice.TRANSPORT_AUTO)
                == BluetoothDevice.TRANSPORT_LE) {
            // MidiManager also reports removal on Android versions without the transport extra.
            // A classic Bluetooth audio link for the same instrument can disconnect independently.
            BluetoothDevice device = intent.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE);
            if (connection.target.bluetooth.equals(device)) {
                closeConnection("device_lost");
                refreshDevices();
            }
        }
    }

    private void refreshDevices() {
        if (!available() || !hasPermissions()) {
            return;
        }
        Iterable<MidiDeviceInfo> availableDevices;
        try {
            availableDevices = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU
                    ? midi.getDevicesForTransport(MidiManager.TRANSPORT_MIDI_BYTE_STREAM)
                    : Arrays.asList(midi.getDevices());
        } catch (RuntimeException failure) {
            operationFailed("discovery_failed", failure);
            return;
        }
        for (Candidate candidate : candidates.values()) {
            candidate.exposed = null;
        }
        for (MidiDeviceInfo info : availableDevices) {
            if (info.getType() != MidiDeviceInfo.TYPE_BLUETOOTH || info.getOutputPortCount() == 0) {
                continue;
            }
            BluetoothDevice bluetooth = info.getProperties().getParcelable(MidiDeviceInfo.PROPERTY_BLUETOOTH_DEVICE);
            String key = bluetooth == null ? "android:" + info.getId() : bluetooth.getAddress();
            Candidate candidate = candidate(key, bluetooth);
            candidate.exposed = info;
            candidate.exposedName = info.getProperties().getString(MidiDeviceInfo.PROPERTY_NAME);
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

    private Candidate candidate(String key, BluetoothDevice bluetooth) {
        Candidate existing = candidates.get(key);
        if (existing != null) {
            return existing;
        }
        Candidate created = new Candidate("midi-" + ++nextId, bluetooth);
        candidates.put(key, created);
        return created;
    }

    private void publishDevices() {
        JSONArray array = new JSONArray();
        for (Candidate candidate : candidates.values()) {
            String deviceState = connection != null && connection.target == candidate ? state : "available";
            try {
                array.put(new JSONObject().put("id", candidate.id).put("name", candidate.name())
                        .put("transport", "Bluetooth").put("state", deviceState));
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
                setState("bluetooth_off");
                return;
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S && !legacyLocationEnabled()) {
                send("recoverable_error", "location_off");
                return;
            }
            BluetoothLeScanner scanner = adapter.getBluetoothLeScanner();
            if (scanner == null) {
                send("recoverable_error", "scan_failed");
                return;
            }
            candidates.clear();
            setState("idle");
            refreshDevices();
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
            return activity.getSystemService(LocationManager.class).isLocationEnabled();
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
            Log.d(NAME, "Stopping BLE scan", failure);
        }
        send("scan_changed", false);
        if (reportEmpty && candidates.isEmpty()) {
            send("recoverable_error", "no_devices");
        }
    }

    private final class Scan extends ScanCallback {
        final BluetoothLeScanner scanner;
        final Runnable timeout = () -> endScan(true);

        Scan(BluetoothLeScanner scanner) { this.scanner = scanner; }

        @Override public void onScanResult(int callbackType, ScanResult result) {
            worker.post(() -> {
                if (activeScan != this || !available()
                        || (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !result.isConnectable())) {
                    return;
                }
                BluetoothDevice bluetooth = result.getDevice();
                Candidate candidate = candidate(bluetooth.getAddress(), bluetooth);
                candidate.advertised = true;
                ScanRecord record = result.getScanRecord();
                if (record != null && record.getDeviceName() != null) {
                    candidate.advertisedName = record.getDeviceName();
                }
                publishDevices();
            });
        }

        @Override public void onScanFailed(int code) {
            worker.post(() -> {
                if (activeScan == this) {
                    endScan(false);
                    send("recoverable_error", "scan_failed:" + code);
                }
            });
        }
    }

    private void connectDevice(String id) {
        if (!available() || connection != null) {
            return;
        }
        if (!hasPermissions()) {
            activate();
            return;
        }
        Candidate selected = null;
        for (Candidate candidate : candidates.values()) {
            if (candidate.id.equals(id)) {
                selected = candidate;
                break;
            }
        }
        if (selected == null) {
            send("recoverable_error", "device_missing");
            return;
        }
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
            if (selected.advertised || selected.exposed == null) {
                midi.openBluetoothDevice(selected.bluetooth, listener, main);
            } else {
                midi.openDevice(selected.exposed, listener, main);
            }
        } catch (RuntimeException failure) {
            operationFailed("open_failed", failure);
        }
    }

    private void deviceOpened(Connection attempt, MidiDevice device) {
        if (connection != attempt || !available()) {
            close(device);
            return;
        }
        if (device == null) {
            failConnection("open_failed");
            return;
        }
        attempt.device = device;
        attempt.androidId = device.getInfo().getId();
        try {
            for (MidiDeviceInfo.PortInfo port : device.getInfo().getPorts()) {
                if (port.getType() == MidiDeviceInfo.PortInfo.TYPE_OUTPUT) {
                    attempt.port = device.openOutputPort(port.getPortNumber());
                    if (attempt.port != null) {
                        break;
                    }
                }
            }
            if (attempt.port == null) {
                failConnection("no_output");
                return;
            }
            attempt.port.connect(attempt.receiver);
            worker.removeCallbacks(attempt.timeout);
            activeSession = attempt.session;
            setState("connected");
        } catch (RuntimeException failure) {
            operationFailed("no_output", failure);
        }
    }

    private void failConnection(String reason) {
        closeConnection(null);
        setState("error");
        send("recoverable_error", reason);
    }

    private void closeConnection(String reason) {
        Connection closing = connection;
        if (closing == null) {
            return;
        }
        connection = null;
        activeSession = 0;
        worker.removeCallbacks(closing.timeout);
        if (closing.port != null) {
            closing.port.disconnect(closing.receiver);
            close(closing.port);
        }
        close(closing.device);
        setState(reason == null ? "idle" : "lost");
        if (reason != null) {
            send("device_disconnected", reason);
        }
    }

    private void operationFailed(String reason, RuntimeException failure) {
        Log.w(NAME, reason, failure);
        if (failure instanceof SecurityException && !hasPermissions()) {
            activate();
        } else if (connection != null && "connecting".equals(state)) {
            failConnection(reason);
        } else {
            endScan(false);
            send("recoverable_error", reason);
        }
    }

    private static void close(Closeable resource) {
        if (resource != null) {
            try {
                resource.close();
            } catch (IOException | RuntimeException failure) {
                Log.d(NAME, "Closing MIDI resource", failure);
            }
        }
    }

    private void setState(String value) {
        state = value;
        Candidate target = connection == null ? null : connection.target;
        send("connection_changed", value, target == null ? "" : target.id,
                target == null ? "" : target.name(), activeSession);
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
        String advertisedName;
        String exposedName;
        boolean advertised;
        MidiDeviceInfo exposed;

        Candidate(String id, BluetoothDevice bluetooth) {
            this.id = id;
            this.bluetooth = bluetooth;
        }

        String name() {
            if (advertisedName != null && !advertisedName.trim().isEmpty()) {
                return advertisedName;
            }
            return exposedName == null || exposedName.trim().isEmpty() ? "Bluetooth MIDI" : exposedName;
        }
    }

    private final class Connection {
        final Candidate target;
        final int session = ++nextSession;
        final Runnable timeout = () -> failConnection("connect_timeout");
        MidiDevice device;
        MidiOutputPort port;
        int androidId = -1;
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

        Connection(Candidate target) { this.target = target; }
    }
}
