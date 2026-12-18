package com.yayalin.savemoneykid;

import org.junit.Test;
import static org.junit.Assert.*;

public class LocalAppLockTest {
    @Test public void onlySixAsciiDigitsAndNotStraightSequencesForSetup(){
        assertTrue(LocalAppLock.valid("123456".toCharArray()));
        assertFalse(LocalAppLock.eligible("123456".toCharArray()));
        assertFalse(LocalAppLock.eligible("109876".toCharArray()));
        assertFalse(LocalAppLock.eligible("444444".toCharArray()));
        assertFalse(LocalAppLock.eligible("１２３４５６".toCharArray()));
        assertTrue(LocalAppLock.eligible("372916".toCharArray()));
    }
    @Test public void locksAfterGraceAndAcrossFreshSessions(){
        LocalAppLock.Session session=new LocalAppLock.Session();
        assertTrue(session.locked(true));assertFalse(session.locked(false));session.allow();
        assertFalse(session.locked(true));session.background(100);
        session.foreground(100+LocalAppLock.GRACE_MS);assertFalse(session.locked(true));
        session.background(200);session.background(300);session.foreground(201+LocalAppLock.GRACE_MS);
        assertTrue(session.locked(true));session.allow();session.reset();assertTrue(session.locked(true));
    }
    @Test public void wrongAttemptsHaveEscalatingPersistentDelayPolicy(){
        assertEquals(0,LocalAppLock.delay(4));assertEquals(30000,LocalAppLock.delay(5));
        assertEquals(60000,LocalAppLock.delay(6));assertEquals(1800000,LocalAppLock.delay(50));
    }
}
