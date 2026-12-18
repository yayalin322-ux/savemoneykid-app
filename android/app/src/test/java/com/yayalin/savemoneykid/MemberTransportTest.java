package com.yayalin.savemoneykid;
import org.junit.Test;
import static org.junit.Assert.*;
public class MemberTransportTest {
    @Test public void onlyFrozenRoutesAndMethodsAreAccepted(){
        assertTrue(MemberTransport.allowed("POST","/api/account/native/challenge"));
        assertTrue(MemberTransport.allowed("DELETE","/api/account/deletion"));
        assertTrue(MemberTransport.allowed("GET","/api/feedback/a1-b2_c3"));
        assertFalse(MemberTransport.allowed("GET","/api/feedback/../account/profile"));
        assertFalse(MemberTransport.allowed("POST","/api/account/profile"));
        assertFalse(MemberTransport.allowed("GET","//example.invalid/api/account/profile"));
        assertFalse(MemberTransport.safeBearer("invalid\r\nvalue"));
        assertTrue(MemberTransport.safeBearer("synthetic-token_9"));
    }
}
