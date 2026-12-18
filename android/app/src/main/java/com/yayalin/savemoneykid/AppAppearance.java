package com.yayalin.savemoneykid;

import android.content.Context;
import android.content.SharedPreferences;
import android.content.res.Configuration;
import androidx.appcompat.app.AppCompatDelegate;

/** App appearance is independent of the launcher widget and member preferences. */
final class AppAppearance {
    enum Mode {
        SYSTEM("隨系統",AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM),
        LIGHT("淺色",AppCompatDelegate.MODE_NIGHT_NO),
        DARK("深色",AppCompatDelegate.MODE_NIGHT_YES);
        final String label;final int delegate;
        Mode(String label,int delegate){this.label=label;this.delegate=delegate;}
    }
    static final String PREFS="app_appearance";
    static Mode mode(Context context){
        try{return Mode.valueOf(context.getSharedPreferences(PREFS,0).getString("mode","SYSTEM"));}
        catch(IllegalArgumentException failure){return Mode.SYSTEM;}
    }
    static boolean reduced(Context c){return c.getSharedPreferences(PREFS,0).getBoolean("reduce",false);}
    static SharedPreferences preferences(Context c){return c.getSharedPreferences(PREFS,0);}
    static boolean dark(Context c){
        Mode value=mode(c);
        return value==Mode.DARK||value==Mode.SYSTEM&&(c.getResources().getConfiguration().uiMode&Configuration.UI_MODE_NIGHT_MASK)==Configuration.UI_MODE_NIGHT_YES;
    }
    static final class Colors {
        final int bg,card,ink,muted,accent,yellow,border,green,cream,peach,shadow;
        final boolean dark;
        Colors(boolean dark){
            this.dark=dark;
            bg=dark?0xFF201916:MainActivity.BG;card=dark?0xFF302622:MainActivity.CARD;
            ink=dark?0xFFFFECDA:MainActivity.INK;muted=dark?0xFFD2BFB3:MainActivity.MUTED;
            accent=dark?0xFFF5A39D:MainActivity.ACCENT;yellow=MainActivity.YELLOW;
            border=dark?0xFF776052:MainActivity.BORDER;green=dark?0xFF9EE1BF:MainActivity.GREEN;
            cream=dark?0xFF3B2F28:MainActivity.CREAM;peach=dark?0xFF4B302C:0xFFFBE4DC;
            shadow=dark?0xFF120C09:MainActivity.INK;
        }
        int textOn(int fill){
            if(fill==yellow)return MainActivity.INK;
            if(fill==accent)return dark?0xFF301611:0xFFFFFFFF;
            return ink;
        }
    }
}
