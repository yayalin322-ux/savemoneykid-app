package com.yayalin.savemoneykid;

import org.junit.Test;
import static org.junit.Assert.assertEquals;

public class RadialEntryFanTest {
    @Test public void mapsClockwiseSectorsAndCancelsOutside() {
        assertEquals(0,RadialEntryFan.sector(1,-50,20,100,4));
        assertEquals(1,RadialEntryFan.sector(50,1,20,100,4));
        assertEquals(2,RadialEntryFan.sector(-1,50,20,100,4));
        assertEquals(3,RadialEntryFan.sector(-50,-1,20,100,4));
        assertEquals(9,RadialEntryFan.sector(-1,-50,20,100,10));
        assertEquals(RadialEntryFan.CENTER,RadialEntryFan.sector(3,3,20,100,4));
        assertEquals(RadialEntryFan.OUTSIDE,RadialEntryFan.sector(100,100,20,100,4));
    }
}
