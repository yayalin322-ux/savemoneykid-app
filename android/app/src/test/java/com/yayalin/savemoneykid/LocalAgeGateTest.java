package com.yayalin.savemoneykid;

import org.junit.Test;
import org.json.JSONObject;
import java.time.LocalDate;
import static org.junit.Assert.*;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk=33)
public class LocalAgeGateTest {
    @Test public void birthdayBoundaryRejectsFutureAndAbsent() {
        LocalDate today=LocalDate.of(2026,12,19);
        assertTrue(LocalAgeGate.adult(today.minusYears(18),today));
        assertFalse(LocalAgeGate.adult(today.minusYears(18).plusDays(1),today));
        assertFalse(LocalAgeGate.adult(today.plusDays(1),today));
        assertFalse(LocalAgeGate.adult(null,today));
        assertFalse(LocalAgeGate.adult(today.minusYears(121),today));
    }
    @Test public void marksUnicodeVariantsAndExplicitTagsWithoutMatchingOrdinaryItems()throws Exception {
        assertTrue(LocalAgeGate.restrictedText("Dｕrex 柔滑商品"));
        assertTrue(LocalAgeGate.restrictedText("保-險　套"));
        assertTrue(LocalAgeGate.restrictedText("18＋ 專區"));
        assertTrue(LocalAgeGate.restrictedText("美廉社 巷口酒窖葡萄酒"));
        assertTrue(LocalAgeGate.restricted(new JSONObject().put("minimumAge",18)));
        assertFalse(LocalAgeGate.restricted(new JSONObject().put("minimumAge",12)));
        assertFalse(LocalAgeGate.restrictedText("保溫隨行杯", "針織內衣", "洗面乳"));
        SiteEvents.Offer offer=new SiteEvents.Offer(new JSONObject().put("title","每週優惠").put("summary","指定啤酒折扣"),2026);
        assertTrue(offer.restricted);
    }
}
