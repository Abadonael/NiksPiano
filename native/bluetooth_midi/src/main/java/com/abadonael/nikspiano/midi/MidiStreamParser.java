package com.abadonael.nikspiano.midi;

/** Stateful MIDI 1.0 byte-stream parser. One instance per open output port. */
final class MidiStreamParser {
    interface Listener {
        void onMessage(int status, int data1, int data2, long timestampNanos);
    }

    private final Listener listener;
    private int runningStatus;
    private int data1 = -1;
    private int systemBytes;
    private boolean inSysEx;

    MidiStreamParser(Listener listener) {
        this.listener = listener;
    }

    void receive(byte[] data, int offset, int count, long timestampNanos) {
        for (int i = offset; i < offset + count; i++) {
            int value = data[i] & 0xFF;
            if (value >= 0xF8) {
                continue; // Realtime bytes never interrupt even a partially received message.
            }
            if (value >= 0x80) {
                data1 = -1;
                runningStatus = value < 0xF0 ? value : 0;
                inSysEx = value == 0xF0;
                systemBytes = switch (value) {
                    case 0xF1, 0xF3 -> 1;
                    case 0xF2 -> 2;
                    default -> 0;
                };
            } else if (inSysEx) {
                continue;
            } else if (systemBytes > 0) {
                systemBytes--;
            } else if (runningStatus != 0) {
                receiveChannelData(value, timestampNanos);
            }
        }
    }

    private void receiveChannelData(int value, long timestampNanos) {
        int command = runningStatus & 0xF0;
        if (command == 0xC0 || command == 0xD0) {
            return; // Program change and channel pressure have only one data byte.
        }
        if (data1 < 0) {
            data1 = value;
            return;
        }
        if (command == 0x80 || command == 0x90 || command == 0xB0) {
            int status = command == 0x90 && value == 0 ? runningStatus - 0x10 : runningStatus;
            listener.onMessage(status, data1, value, timestampNanos);
        }
        data1 = -1;
    }
}
