package com.yayalin.savemoneykid;

import static org.junit.Assert.*;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import org.json.JSONObject;
import org.junit.Test;
import org.junit.runner.RunWith;
import org.robolectric.RobolectricTestRunner;
import org.robolectric.annotation.Config;

@RunWith(RobolectricTestRunner.class)
@Config(sdk=33)
public class FeedbackRepositoryTest {
    static final class Memory implements FeedbackRepository.Storage {
        String value="{}";
        @Override public JSONObject read()throws Exception{return new JSONObject(value);}
        @Override public void write(JSONObject data){value=data.toString();}
    }
    static MemberTransport.Response fixture(int status,String json){return new MemberTransport.Response(status,json.getBytes(StandardCharsets.UTF_8));}
    @Test public void lostResponseRestartsUsingTheSameConfirmedAnonymousRequest()throws Exception{
        Memory memory=new Memory();String[] first={null,null};int[] sends={0};
        MemberTransport.Call mock=(method,path,raw,bearer,key)->{
            if(method.equals("GET")){
                assertEquals("/api/feedback/fixture_ticket",path);assertEquals("synthetic-receipt",bearer);assertNull(key);assertNull(raw);
                return fixture(200,"{\"id\":\"fixture_ticket\",\"status\":\"replied\",\"replies\":[{\"content\":\"這是一則測試回覆\"}]}");
            }
            assertEquals("POST",method);assertEquals("/api/feedback",path);assertNull(bearer);assertNotNull(key);
            String body=new String(raw,StandardCharsets.UTF_8);
            if(sends[0]++==0){first[0]=key;first[1]=body;throw new IOException("Synthetic lost response");}
            assertEquals(first[0],key);assertEquals(first[1],body);
            return fixture(200,"{\"id\":\"fixture_ticket\",\"receiptToken\":\"synthetic-receipt\"}");
        };
        FeedbackRepository original=new FeedbackRepository(memory,mock);
        FeedbackRepository.Draft draft=FeedbackRepository.Draft.make(" 測試發票的顯示方式 ","0.4.1",2,Instant.parse("2026-12-18T10:00:00Z"));
        assertThrows(IOException.class,()->original.send(draft));
        JSONObject proof=new JSONObject(first[1]);assertEquals(5,proof.length());
        assertEquals("android",proof.getString("platform"));assertEquals("bug",proof.getString("category"));
        assertFalse(proof.has("email"));assertFalse(proof.has("ledger"));
        FeedbackRepository afterRestart=new FeedbackRepository(memory,mock);
        FeedbackRepository.Draft changed=FeedbackRepository.Draft.make("另外一個不同的測試", "0.4.1",2,Instant.now());
        assertThrows(IOException.class,()->afterRestart.send(changed));
        assertEquals(1,sends[0]);
        FeedbackRepository.State state=afterRestart.send(afterRestart.state().pending);
        assertNull(state.pending);assertEquals(1,state.history.size());
        assertEquals("這是一則測試回覆",afterRestart.reply(state.history.get(0)));
        assertTrue(afterRestart.removeLocal(state.history.get(0)).history.isEmpty());
    }
    @Test public void tamperingAndWrongPurposeCannotOpenAnEncryptedReceipt()throws Exception{
        byte[] scratch=new byte[32];new java.security.SecureRandom().nextBytes(scratch);
        javax.crypto.SecretKey key=new javax.crypto.spec.SecretKeySpec(scratch,"AES");
        byte[] data="synthetic report".getBytes(StandardCharsets.UTF_8), aad="feedback-v1".getBytes(StandardCharsets.UTF_8);
        byte[] first=EncryptedJsonVault.encode(key,data,aad), second=EncryptedJsonVault.encode(key,data,aad);
        assertFalse(java.util.Arrays.equals(first,second));assertArrayEquals(data,EncryptedJsonVault.decode(key,first,aad));
        assertThrows(javax.crypto.AEADBadTagException.class,()->EncryptedJsonVault.decode(key,first,new byte[]{2}));
        first[first.length-1]^=1;
        assertThrows(javax.crypto.AEADBadTagException.class,()->EncryptedJsonVault.decode(key,first,aad));
    }
}
