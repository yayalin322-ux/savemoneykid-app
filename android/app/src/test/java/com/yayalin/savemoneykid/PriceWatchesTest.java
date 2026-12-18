package com.yayalin.savemoneykid;

import static org.junit.Assert.assertEquals;
import org.junit.Test;

public class PriceWatchesTest {
    @Test public void comparesOnlyTrackedItemsAndDoesNotAlertOnFirstObservation() {
        assertEquals(PriceWatches.Change.NONE,PriceWatches.compare(null,80,true,true,true));
        assertEquals(PriceWatches.Change.NONE,PriceWatches.compare(100,80,false,false,true));
        assertEquals(PriceWatches.Change.DOWN,PriceWatches.compare(100,80,false,true,true));
        assertEquals(PriceWatches.Change.NONE,PriceWatches.compare(80,100,false,true,true));
    }
    @Test public void explicitWatchCatchesBothDirectionsAndGlobalSwitchSuppressesAlerts() {
        assertEquals(PriceWatches.Change.UP,PriceWatches.compare(80,100,true,false,true));
        assertEquals(PriceWatches.Change.DOWN,PriceWatches.compare(100,80,true,false,true));
        assertEquals(PriceWatches.Change.NONE,PriceWatches.compare(80,80,true,true,true));
        assertEquals(PriceWatches.Change.NONE,PriceWatches.compare(80,100,true,true,false));
    }
    @Test public void defersOvernightToUsualLocalTimeWithoutRequiringAnExactAlarm() {
        java.time.ZoneId local=java.time.ZoneId.of("Asia/Taipei");
        java.time.ZonedDateTime early=java.time.ZonedDateTime.of(2026,12,18,3,2,0,0,local);
        assertEquals(early.withHour(21).withMinute(5),PriceWatches.quietDelivery(early,21));
        assertEquals(early.plusDays(1).withHour(2).withMinute(5),PriceWatches.quietDelivery(early,2));
        assertEquals(null,PriceWatches.quietDelivery(early.withHour(7),21));
        int[] hours=new int[24];
        assertEquals(21,PriceWatches.activeHour(hours));
        hours[2]=2;
        assertEquals(21,PriceWatches.activeHour(hours));
        hours[2]=3;
        assertEquals(2,PriceWatches.activeHour(hours));
        hours[18]=4;
        assertEquals(18,PriceWatches.activeHour(hours));
    }
}
