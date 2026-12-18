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
@org.robolectric.annotation.GraphicsMode(org.robolectric.annotation.GraphicsMode.Mode.NATIVE)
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
    @Test public void atomicPostingHandlesDuplicateAndCorruptLedger() throws Exception {
        JSONObject q=examples().getJSONObject(1);ReceiptQr full=ReceiptQr.parse(q.getString("left"),q.getString("right"));
        java.io.File dir=java.nio.file.Files.createTempDirectory("expense-receipt-test").toFile();
        ExpenseStore store=new ExpenseStore(dir);
        assertEquals(ExpenseStore.Post.INVALID,store.saveReceipt(full,true,Collections.singletonList("購物")));
        assertEquals(0,store.all().size());
        assertEquals(ExpenseStore.Post.SAVED,store.saveReceipt(full,true,Arrays.asList("購物","購物","飲料")));
        ExpenseStore reopened=new ExpenseStore(dir);
        assertEquals(3,reopened.all().size());assertEquals(340,ExpenseStore.total(reopened.all()),0);
        assertEquals(ExpenseStore.Post.DUPLICATE,reopened.saveReceipt(full,false,Collections.singletonList("購物")));
        java.io.File damaged=new java.io.File(dir,"expenses.json");
        java.nio.file.Files.write(damaged.toPath(),"invalid-json".getBytes(StandardCharsets.UTF_8));
        assertEquals(ExpenseStore.Post.UNAVAILABLE,new ExpenseStore(dir).saveReceipt(full,false,Collections.singletonList("購物")));
        assertEquals("invalid-json",new String(java.nio.file.Files.readAllBytes(damaged.toPath()),StandardCharsets.UTF_8));
    }
    @Test public void decodesTwoActualQrRasterImagesInOneSyntheticPhoto() throws Exception {
        JSONObject q=examples().getJSONObject(1);
        android.graphics.Bitmap synthetic=android.graphics.Bitmap.createBitmap(660,380,android.graphics.Bitmap.Config.ARGB_8888);
        synthetic.eraseColor(android.graphics.Color.WHITE);
        String[] values={q.getString("left"),q.getString("right")};
        java.util.Map<com.google.zxing.EncodeHintType,Object> hints=new java.util.EnumMap<>(com.google.zxing.EncodeHintType.class);
        hints.put(com.google.zxing.EncodeHintType.CHARACTER_SET,"UTF-8");
        com.google.zxing.qrcode.QRCodeWriter writer=new com.google.zxing.qrcode.QRCodeWriter();
        for(int index=0;index<2;index++){
            com.google.zxing.common.BitMatrix pattern=writer.encode(values[index],com.google.zxing.BarcodeFormat.QR_CODE,240,240,hints);
            int[] pix=new int[240*240];
            for(int y=0;y<240;y++)for(int x=0;x<240;x++)pix[y*240+x]=pattern.get(x,y)?android.graphics.Color.BLACK:android.graphics.Color.WHITE;
            synthetic.setPixels(pix,0,240,60+index*300,70,240,240);
        }
        assertEquals(340,ReceiptPhoto.decode(synthetic).total);
        assertTrue(ReceiptPhoto.decode(synthetic).complete);
        synthetic.recycle();
    }
    @org.junit.Test public void packedCameraPlaneIgnoresPaddingAndReadsCroppedPixels(){
        java.nio.ByteBuffer plane=java.nio.ByteBuffer.wrap(new byte[]{0,1,2,3,91,92,4,5,6,7,93,94,8,9,10,11});
        org.junit.Assert.assertArrayEquals(new byte[]{5,6,9,10},ReceiptPhoto.copyLuminance(plane,6,1,1,1,2,2));
        org.junit.Assert.assertEquals(0,plane.position());
        try{ReceiptPhoto.copyLuminance(plane,6,1,1,1,2,3);org.junit.Assert.fail("accepted incomplete camera plane");}
        catch(IllegalArgumentException expected){ }
    }
}
