package com.abadonael.nikspiano.midi;

import org.junit.Test;

import java.io.Closeable;

import static com.abadonael.nikspiano.midi.MidiOpenAttempt.Result.*;
import static org.junit.Assert.*;

public class MidiOpenAttemptTest {
    private static final class Handle implements Closeable {
        int closes;

        @Override public void close() {
            closes++;
        }
    }

    private static final class Platform implements MidiOpenAttempt.Platform<Handle, Handle> {
        MidiOpenAttempt.Metadata metadata = new MidiOpenAttempt.Metadata(42, new int[]{0});
        Handle port = new Handle();
        int inspections;
        int attachments;
        boolean failAttach;

        @Override public MidiOpenAttempt.Metadata inspect(Handle device) {
            inspections++;
            return metadata;
        }

        @Override public Handle openOutput(Handle device, int number) {
            return port;
        }

        @Override public void attach(Handle port) {
            if (failAttach) {
                throw new IllegalStateException("Output port closed");
            }
            attachments++;
        }
    }

    private MidiOpenAttempt<Handle, Handle> attempt() {
        return new MidiOpenAttempt<>(handle -> ((Handle) handle).close());
    }

    @Test public void nonNullDeviceWithNullMetadataClosesAndAllowsRetry() {
        Platform platform = new Platform();
        platform.metadata = null;
        Handle malformed = new Handle();
        MidiOpenAttempt<Handle, Handle> failed = attempt();

        assertEquals(METADATA_MISSING, failed.opened(malformed, platform));
        assertFalse(failed.isPending());
        assertEquals(-1, failed.androidId());
        assertEquals(1, malformed.closes);
        assertEquals(0, platform.attachments);
        assertEquals(IGNORED, failed.opened(malformed, platform));
        failed.close();
        assertEquals(1, malformed.closes);

        assertEquals(CONNECTED, attempt().opened(new Handle(), new Platform()));
    }

    @Test public void nullDeviceFailsWithoutInspectingIt() {
        Platform platform = new Platform();
        MidiOpenAttempt<Handle, Handle> attempt = attempt();
        assertEquals(OPEN_FAILED, attempt.opened(null, platform));
        assertFalse(attempt.isPending());
        assertEquals(0, platform.inspections);
    }

    @Test public void noAdvertisedOutputPortsClosesTheDevice() {
        Platform platform = new Platform();
        platform.metadata = new MidiOpenAttempt.Metadata(42, new int[0]);
        Handle device = new Handle();
        assertEquals(NO_OUTPUT, attempt().opened(device, platform));
        assertEquals(1, device.closes);
        assertEquals(0, platform.attachments);
    }

    @Test public void nullOutputPortClosesTheDevice() {
        Platform platform = new Platform();
        platform.port = null;
        Handle device = new Handle();
        assertEquals(NO_OUTPUT, attempt().opened(device, platform));
        assertEquals(1, device.closes);
        assertEquals(0, platform.attachments);
    }

    @Test public void failedReceiverAttachmentCanReleaseBothHandles() {
        Platform platform = new Platform();
        platform.failAttach = true;
        Handle device = new Handle();
        MidiOpenAttempt<Handle, Handle> attempt = attempt();
        assertThrows(IllegalStateException.class, () -> attempt.opened(device, platform));
        attempt.close();
        attempt.close();
        assertEquals(1, device.closes);
        assertEquals(1, platform.port.closes);
        assertEquals(-1, attempt.androidId());
    }

    @Test public void callbackAfterCancellationIsClosedWithoutOpeningAPort() {
        Platform platform = new Platform();
        MidiOpenAttempt<Handle, Handle> cancelled = attempt();
        cancelled.close();
        Handle late = new Handle();
        assertEquals(IGNORED, cancelled.opened(late, platform));
        assertEquals(IGNORED, cancelled.opened(late, platform));
        assertEquals(1, late.closes);
        assertEquals(0, platform.inspections);
    }

    @Test public void callbackAfterTimeoutCannotDisplaceANewerConnection() {
        MidiOpenAttempt<Handle, Handle> expired = attempt();
        expired.close();
        Handle activeDevice = new Handle();
        MidiOpenAttempt<Handle, Handle> active = attempt();
        Platform platform = new Platform();
        assertEquals(CONNECTED, active.opened(activeDevice, platform));

        Handle late = new Handle();
        assertEquals(IGNORED, expired.opened(late, platform));
        assertEquals(1, late.closes);
        assertEquals(0, activeDevice.closes);
        assertEquals(42, active.androidId());
        assertEquals(1, platform.attachments);
    }

    @Test public void duplicateCallbackDoesNotCloseOrReattachTheActiveDevice() {
        Platform platform = new Platform();
        Handle device = new Handle();
        MidiOpenAttempt<Handle, Handle> attempt = attempt();
        assertEquals(CONNECTED, attempt.opened(device, platform));
        assertFalse(attempt.isPending());
        assertEquals(IGNORED, attempt.opened(device, platform));
        assertEquals(1, platform.attachments);
        assertEquals(0, device.closes);
        attempt.close();
        attempt.close();
        assertEquals(1, device.closes);
        assertEquals(1, platform.port.closes);
    }
}
