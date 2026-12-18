package com.yayalin.savemoneykid;

import static org.junit.Assert.*;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.List;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk = 33)
public class SiteEventsTest {
    @Test public void parsesCalendarLabelsButNeverTreatsRangesAsADate() {
        assertEquals(LocalDate.of(2026, 12, 18), SiteEvents.parseDate("2026-12-18",2027));
        assertEquals(LocalDate.of(2027, 12, 18), SiteEvents.parseDate("12月18日",2027));
        assertEquals(LocalDate.of(2026, 12, 18), SiteEvents.parseDate("2026年12月18日",2027));
        assertNull(SiteEvents.parseDate("12/18–12/30",2026));
        assertNull(SiteEvents.parseDate("2026-02-30",2026));
    }
    @Test public void retainsDisplayLabelsAndRejectsUnsafeSourceLinks() throws Exception {
        String json="{\"events\":[{\"id\":123,\"eventDate\":\"12/18–12/30\",\"title\":\"測試優惠\",\"linkUrl\":\"javascript:alert(1)\"}]}";
        List<SiteEvents.Offer> parsed=SiteEvents.parse(json.getBytes(StandardCharsets.UTF_8),2026);
        assertEquals(1,parsed.size());
        assertNull(parsed.get(0).date);
        assertNull(parsed.get(0).source);
        assertEquals("12/18–12/30",parsed.get(0).label);
        assertNull(SiteEvents.safeLink("https://forged.test@real.test/"));
        assertEquals("https://example.invalid/landing",parsed.get(0).sourceFrom("來源：https://example.invalid/landing"));
    }
}
