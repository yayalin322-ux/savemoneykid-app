package com.yayalin.savemoneykid;

import static org.junit.Assert.*;
import java.time.LocalDate;
import java.util.Arrays;
import java.util.List;
import org.junit.Test;

public class LedgerStatsTest {
    @Test public void rangesAndChartBucketsPreserveDateOnlyAndMinorPrecision() {
        LocalDate now=LocalDate.of(2024,2,29);
        List<Expense> entries=Arrays.asList(
            new Expense(1,"2024-02-29",75.25,"飲料","測試",3),new Expense(2,"2024-02-25",20,"餐飲","",2),
            new Expense(3,"2024-02-01",100,"購物","",1),new Expense(4,"2024-03-01",8,"其他","",4),
            new Expense(5,"2024-02-30",999,"其他","",5),new Expense(6,"2023-12-31",60,"其他","",6));
        LedgerStats month=new LedgerStats(LedgerStats.Period.MONTH,0,now,entries);
        assertEquals(29,month.bars.length);assertEquals(195.25,month.total,0.001);assertEquals(75.25,month.bars[28],0.001);
        LedgerStats week=new LedgerStats(LedgerStats.Period.WEEK,0,now,entries);
        assertEquals(LocalDate.of(2024,2,25),week.start);assertEquals(LocalDate.of(2024,3,3),week.endExclusive);
        assertEquals(103.25,week.total,0.001);assertEquals(20,week.bars[0],0.001);assertEquals(8,week.bars[5],0.001);
        LedgerStats year=new LedgerStats(LedgerStats.Period.YEAR,0,now,entries);
        assertEquals(12,year.bars.length);assertEquals(195.25,year.bars[1],0.001);assertEquals(8,year.bars[2],0.001);
        assertEquals(60,new LedgerStats(LedgerStats.Period.YEAR,-1,now,entries).total,0.001);
    }
}
