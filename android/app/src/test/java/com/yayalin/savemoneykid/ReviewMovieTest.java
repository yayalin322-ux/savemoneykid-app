package com.yayalin.savemoneykid;

import java.nio.ByteBuffer;
import java.io.IOException;
import org.junit.Test;
import static org.junit.Assert.*;

public class ReviewMovieTest {
    @Test public void convertsBlackWhiteAndRedToLimitedRangeI420(){
        byte[] actual=new byte[6];
        ReviewMovie.toI420(new int[]{0xFF000000,0xFFFFFFFF,0xFF000000,0xFFFFFFFF},2,2,actual);
        assertArrayEquals(new byte[]{16,(byte)235,16,(byte)235,(byte)128,(byte)128},actual);
        ReviewMovie.toI420(new int[]{0xFFFF0000,0xFFFF0000,0xFFFF0000,0xFFFF0000},2,2,actual);
        assertArrayEquals(new byte[]{82,82,82,82,90,(byte)240},actual);
    }
    @Test public void writesPaddingAndInterleavedChromaWithoutAffectingOtherBytes()throws Exception{
        byte[] output=new byte[]{99,99,99,99,99,99,99,99,99,99,99,99};ByteBuffer plane=ByteBuffer.wrap(output);
        plane.position(1);
        ReviewMovie.copyPlane(new byte[]{1,2,3,4},0,2,2,plane,6,2,0,0);
        assertArrayEquals(new byte[]{99,1,99,2,99,99,99,3,99,4,99,99},output);
        assertEquals(1,plane.position());
        assertThrows(IOException.class,()->ReviewMovie.copyPlane(new byte[]{1,2,3,4},0,2,2,plane,10,2,0,0));
    }
}
