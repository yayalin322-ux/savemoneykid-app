package com.yayalin.savemoneykid;

import java.time.ZoneId;
import java.time.ZonedDateTime;
import org.junit.Test;
import static org.junit.Assert.*;

public class LedgerReminderTest {
    @Test public void nextLocalHourDoesNotImmediatelyReplayPassedReminder(){
        ZonedDateTime original=ZonedDateTime.of(2026,12,18,20,40,0,0,ZoneId.of("Asia/Taipei"));
        assertEquals(original.withHour(21).withMinute(0),LedgerReminder.next(original,21));
        assertEquals(original.plusDays(1).withHour(20).withMinute(0),LedgerReminder.next(original,20));
        ZonedDateTime exact=original.withHour(21).withMinute(0);
        assertEquals(exact.plusDays(1),LedgerReminder.next(exact,21));
    }
}
