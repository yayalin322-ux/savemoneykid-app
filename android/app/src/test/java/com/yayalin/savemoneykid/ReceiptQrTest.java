package com.yayalin.savemoneykid;

import static org.junit.Assert.*;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.Collections;
import java.util.Scanner;
import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk=33)
public class ReceiptQrTest {
    static JSONArray examples() throws Exception {
        try (InputStream source=ReceiptQrTest.class.getResourceAsStream("/mof-qr-examples.json");
             Scanner reader=new Scanner(source,StandardCharsets.UTF_8.name())) {
            return new JSONArray(reader.useDelimiter("\\A").next());
        }
    }
    @Test public void allOfficialFixtureVariantsBalance() throws Exception {
        JSONArray rows=examples();assertEquals(3,rows.length());
        for(int i=0;i<rows.length();i++){
            JSONObject q=rows.getJSONObject(i); ReceiptQr receipt=ReceiptQr.parse(q.getString("left"),q.getString("right"));
            assertEquals("AB11223344",receipt.number);assertEquals(LocalDate.of(2013,5,23),receipt.date);
            assertEquals(340,receipt.total);assertEquals(3,receipt.expectedCount);assertTrue(receipt.complete);
            assertEquals("乾電池",receipt.items.get(0).name);assertEquals(105,receipt.items.get(0).amount);
            assertEquals("口罩",receipt.items.get(1).name);assertEquals(210,receipt.items.get(1).amount);
            assertEquals("牛奶",receipt.items.get(2).name);assertEquals(25,receipt.items.get(2).amount);
        }
    }
    @Test public void missingOrMismatchedLinesCannotBecomeItemLedgerEntries() throws Exception {
        JSONObject q=examples().getJSONObject(1);String left=q.getString("left"),right=q.getString("right");
        ReceiptQr partial=ReceiptQr.parse(left,null), all=ReceiptQr.parse(left,right);
        assertFalse(partial.complete);assertEquals(340,partial.total);assertEquals(all.localDuplicateId,partial.localDuplicateId);
        assertFalse(ReceiptQr.parse(left,right.replace(":210:",":211:")).complete);
        assertFalse(ReceiptQr.parse(left,right.replace("口罩","�罩")).complete);
        assertThrows(IllegalArgumentException.class,()->ReceiptQr.parse(left.replace("1020523","1020230"),right));
        assertThrows(IllegalArgumentException.class,()->ReceiptQr.parse("https://example.invalid",null));
    }
    @Test public void neverCombinesFramesAndRequiresTwoAlignedCodes() throws Exception {
        JSONObject q=examples().getJSONObject(1);
        ReceiptQr.Code left=new ReceiptQr.Code(q.getString("left"),.2f,.4f,.1f,.1f);
        ReceiptQr.Code right=new ReceiptQr.Code(q.getString("right"),.44f,.4f,.1f,.1f);
        ReceiptQr.Code wrongRow=new ReceiptQr.Code(q.getString("right"),.44f,.7f,.1f,.1f);
        assertThrows(IllegalArgumentException.class,()->ReceiptQr.fromOneFrame(Collections.singletonList(left)));
        assertThrows(IllegalArgumentException.class,()->ReceiptQr.fromOneFrame(Collections.singletonList(right)));
        assertThrows(IllegalArgumentException.class,()->ReceiptQr.fromOneFrame(Arrays.asList(left,right,right)));
        assertThrows(IllegalArgumentException.class,()->ReceiptQr.fromOneFrame(Arrays.asList(left,wrongRow)));
        assertTrue(ReceiptQr.fromOneFrame(Arrays.asList(right,left)).complete);
    }
}
