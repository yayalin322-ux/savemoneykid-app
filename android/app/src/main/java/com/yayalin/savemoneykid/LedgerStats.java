package com.yayalin.savemoneykid;

import java.time.LocalDate;
import java.time.DayOfWeek;
import java.time.temporal.ChronoUnit;
import java.time.temporal.TemporalAdjusters;
import java.util.ArrayList;
import java.util.List;

/** No timestamps are fabricated for existing Android date-only entries. */
final class LedgerStats {
    enum Period { WEEK, MONTH, YEAR }
    final Period period;
    final LocalDate start, endExclusive;
    final List<Expense> rows=new ArrayList<>();
    final double[] bars;
    double total;
    LedgerStats(Period period, int offset, LocalDate today, List<Expense> source) {
        this.period=period;
        switch(period){
            case WEEK: start=today.with(TemporalAdjusters.previousOrSame(DayOfWeek.SUNDAY)).plusWeeks(offset);endExclusive=start.plusWeeks(1);break;
            case YEAR: start=today.withDayOfYear(1).plusYears(offset);endExclusive=start.plusYears(1);break;
            default: start=today.withDayOfMonth(1).plusMonths(offset);endExclusive=start.plusMonths(1);break;
        }
        bars=new double[period==Period.YEAR?12:(int)ChronoUnit.DAYS.between(start,endExclusive)];
        for(Expense row:source){
            if(row.date==null||!Double.isFinite(row.amount)||row.amount<=0)continue;
            LocalDate date;
            try{date=LocalDate.parse(row.date);}catch(java.time.DateTimeException ignored){continue;}
            if(date.isBefore(start)||!date.isBefore(endExclusive))continue;
            rows.add(row);total+=row.amount;
            int index=period==Period.YEAR?date.getMonthValue()-1:(int)ChronoUnit.DAYS.between(start,date);
            bars[index]+=row.amount;
        }
        rows.sort(java.util.Comparator.comparing((Expense e)->e.date).thenComparingLong(e->e.createdAt).reversed());
    }
    String label(){
        if(period==Period.YEAR)return start.getYear()+" 年";
        if(period==Period.WEEK){LocalDate last=endExclusive.minusDays(1);return start.getMonthValue()+"/"+start.getDayOfMonth()+" 至 "+last.getMonthValue()+"/"+last.getDayOfMonth();}
        return start.getYear()+" 年 "+start.getMonthValue()+" 月";
    }
}
