package com.yayalin.savemoneykid;
import org.junit.Test;
import static org.junit.Assert.*;
public class PiggySceneTest {
    @Test public void perchesLandAndOnlyAnimateWhenAllowed(){
        assertEquals(-18,PiggyScene.frame(PiggyScene.Pose.PERCH,0,true).y,.0001);
        assertEquals(0,PiggyScene.frame(PiggyScene.Pose.PERCH,1.12,true).y,.0001);
        assertEquals(0,PiggyScene.frame(PiggyScene.Pose.PERCH,.2,false).y,.0001);
        assertTrue(PiggyScene.frame(PiggyScene.Pose.SUCCESS,.2,true).coinVisible);
        assertFalse(PiggyScene.frame(PiggyScene.Pose.SUCCESS,1.12,true).coinVisible);
    }
}
