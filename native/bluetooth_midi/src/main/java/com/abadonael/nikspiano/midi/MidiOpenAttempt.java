package com.abadonael.nikspiano.midi;

import java.io.Closeable;
import java.util.function.Consumer;

/** Owns the handles returned by one asynchronous Android MIDI open. */
final class MidiOpenAttempt<D extends Closeable, P extends Closeable> {
    enum Result {
        IGNORED, CONNECTED, OPEN_FAILED, METADATA_MISSING, NO_OUTPUT
    }

    record Metadata(int id, int[] outputPorts) {}

    interface Platform<D, P> {
        Metadata inspect(D device);
        P openOutput(D device, int number);
        void attach(P port);
    }

    private final Consumer<Closeable> release;
    private boolean pending = true;
    private boolean callbackReceived;
    private D returnedDevice;
    private D device;
    private P port;
    private int androidId = -1;

    MidiOpenAttempt(Consumer<Closeable> release) {
        this.release = release;
    }

    boolean isPending() { return pending; }
    int androidId() { return androidId; }

    Result opened(D openedDevice, Platform<D, P> platform) {
        if (callbackReceived && openedDevice == returnedDevice) {
            return Result.IGNORED;
        }
        boolean accept = pending && !callbackReceived;
        if (!callbackReceived) {
            callbackReceived = true;
            returnedDevice = openedDevice;
        }
        if (!accept) {
            if (openedDevice != null) {
                release.accept(openedDevice);
            }
            return Result.IGNORED;
        }
        device = openedDevice;
        if (device == null) {
            return fail(Result.OPEN_FAILED);
        }
        Metadata info = platform.inspect(device);
        if (info == null) {
            return fail(Result.METADATA_MISSING);
        }
        for (int number : info.outputPorts()) {
            port = platform.openOutput(device, number);
            if (port != null) {
                platform.attach(port);
                pending = false;
                androidId = info.id();
                return Result.CONNECTED;
            }
        }
        return fail(Result.NO_OUTPUT);
    }

    private Result fail(Result result) {
        close();
        return result;
    }

    void close() {
        pending = false;
        androidId = -1;
        P closingPort = port;
        D closingDevice = device;
        port = null;
        device = null;
        if (closingPort != null) {
            release.accept(closingPort);
        }
        if (closingDevice != null) {
            release.accept(closingDevice);
        }
    }
}
