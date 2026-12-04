package com.abadonael.nikspiano.midi;

import static org.junit.Assert.assertEquals;

import org.junit.Test;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;

public class MidiStreamParserTest {
    private final List<String> events = new ArrayList<>();
    private MidiStreamParser parser = new MidiStreamParser((status, first, second, timestamp) ->
            events.add(String.format("%02X %d %d %d", status, first, second, timestamp)));

    @Test public void notesAndReleaseVelocities() {
        receive(10, 0x90, 60, 100, 0x80, 60, 41, 0x90, 62, 0);
        expect("90 60 100 10", "80 60 41 10", "80 62 0 10");
    }

    @Test public void chordRunningStatusAndChannels() {
        receive(20, 0x90, 60, 100, 64, 87, 67, 93, 0x9F, 60, 5, 0x8F, 60, 3);
        expect("90 60 100 20", "90 64 87 20", "90 67 93 20", "9F 60 5 20", "8F 60 3 20");
    }

    @Test public void pedalAndOtherControlChanges() {
        receive(30, 0xB1, 64, 127, 64, 0, 7, 42);
        expect("B1 64 127 30", "B1 64 0 30", "B1 7 42 30");
    }

    @Test public void fragmentedMessagesAndRealtimeBytes() {
        receive(50, 0x90, 69, 0xF8);
        receive(51, 0xFE, 127, 72);
        receive(52, 0xFA);
        receive(53, 65);
        expect("90 69 127 51", "90 72 65 53");
    }

    @Test public void sysexAndSystemCommonCancelRunningStatus() {
        receive(60, 0x90, 60, 100, 0xF0, 1, 0xF8, 2);
        receive(61, 3, 0xF7, 61, 101, 0x91, 62, 102, 0xF2, 1);
        receive(62, 2, 64, 105, 0x81, 62, 0);
        expect("90 60 100 60", "91 62 102 61", "81 62 0 62");
    }

    @Test public void malformedBytesAndMixedMessageLengths() {
        receive(70, 60, 77, 0x90, 60, 0xB0, 64, 53, 0xD0, 99, 100);
        receive(71, 0xC0, 6, 9, 0xE0, 12, 35, 0x90, 127);
        receive(72, 0x80, 0, 127, 0xF0, 20, 0x90, 60, 1, 61);
        expect("B0 64 53 70", "80 0 127 72", "90 60 1 72");
    }

    @Test public void aNewReceiverHasNoPriorRunningStatusOrFragment() {
        receive(80, 0x90, 60, 100, 62);
        parser = new MidiStreamParser((status, first, second, timestamp) ->
                events.add(String.format("%02X %d %d %d", status, first, second, timestamp)));
        receive(81, 70, 0x90, 62, 70, 0x80, 62, 0);
        expect("90 60 100 80", "90 62 70 81", "80 62 0 81");
    }

    private void receive(long timestamp, int... input) {
        byte[] bytes = new byte[input.length + 2];
        bytes[0] = (byte) 0xB0;
        bytes[bytes.length - 1] = (byte) 0xF7;
        for (int i = 0; i < input.length; i++) {
            bytes[i + 1] = (byte) input[i];
        }
        parser.receive(bytes, 1, input.length, timestamp);
    }

    private void expect(String... expected) {
        assertEquals(Arrays.asList(expected), events);
    }
}
