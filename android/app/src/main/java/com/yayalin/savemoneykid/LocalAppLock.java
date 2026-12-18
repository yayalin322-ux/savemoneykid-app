package com.yayalin.savemoneykid;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.SystemClock;
import android.provider.Settings;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import java.io.IOException;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Arrays;
import javax.crypto.KeyGenerator;
import javax.crypto.Mac;
import javax.crypto.SecretKey;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

/** The PIN is never persisted. A salted verifier is bound to a non-exportable Android Keystore key. */
final class LocalAppLock {
    private static final String PREF="local_app_lock_v1", PEPPER_ALIAS="smk-local-applock-hmac-v1";
    static final long GRACE_MS=15*60*1000L;
    private final Context context;
    private final SharedPreferences prefs;
    LocalAppLock(Context context){this.context=context;prefs=context.getSharedPreferences(PREF,0);}
    boolean biometric(){return prefs.getBoolean("biometric",false);}
    boolean pinEnabled(){return prefs.getBoolean("pin",false)||prefs.contains("check")||prefs.contains("salt");}
    boolean enabled(){return biometric()||pinEnabled();}
    boolean setBiometric(boolean value){return prefs.edit().putBoolean("biometric",value).commit();}
    boolean disablePin(){return clearAttempts(prefs.edit().remove("pin").remove("salt").remove("check")).commit();}
    static final class Session {
        private boolean grant;
        private long left=-1;
        boolean locked(boolean enabled){return enabled&&!grant;}
        void allow(){grant=true;}
        void reset(){grant=false;left=-1;}
        void background(long now){if(left<0)left=now;}
        void foreground(long now){if(left>=0&&(now<left||now-left>GRACE_MS))grant=false;left=-1;}
    }
    static boolean valid(char[] pin){
        if(pin.length!=6)return false;
        for(char digit:pin)if(digit<'0'||digit>'9')return false;
        return true;
    }
    static boolean eligible(char[] pin){
        if(!valid(pin))return false;
        boolean same=true,asc=true,desc=true;
        for(int i=1;i<pin.length;i++){
            int step=(pin[i]-pin[i-1]+10)%10;
            same&=step==0;asc&=step==1;desc&=step==9;
        }
        return !same&&!asc&&!desc;
    }
    static long delay(int failures){return failures<5?0:Math.min(1_800_000L,30_000L<<Math.min(failures-5,6));}
    private int boot(){return Settings.Global.getInt(context.getContentResolver(),Settings.Global.BOOT_COUNT,-1);}
    long remainingSeconds(){
        int current=boot();
        long rest=prefs.getLong("blocked_wall",0)-System.currentTimeMillis();
        if(current>=0&&prefs.getInt("blocked_boot",-2)==current)rest=prefs.getLong("blocked_elapsed",0)-SystemClock.elapsedRealtime();
        return (Math.min(1_800_000,Math.max(0,rest))+999)/1000;
    }
    static final class Record{
        final String salt,check;
        Record(byte[] salt,byte[] check){this.salt=Base64.encodeToString(salt,Base64.NO_WRAP);this.check=Base64.encodeToString(check,Base64.NO_WRAP);}
    }
    static Record make(char[] pin)throws Exception{
        if(!eligible(pin))throw new IllegalArgumentException("Invalid PIN format");
        byte[] salt=new byte[24];new SecureRandom().nextBytes(salt);
        byte[] verified=keyedVerifier(pin,salt,true);
        try{return new Record(salt,verified);}finally{Arrays.fill(verified,(byte)0);}
    }
    boolean store(Record record){
        return clearAttempts(prefs.edit().putBoolean("pin",true).putString("salt",record.salt).putString("check",record.check)).commit();
    }
    synchronized boolean matches(char[] pin)throws Exception{
        if(!valid(pin)||remainingSeconds()>0)return false;
        String saltEncoded=prefs.getString("salt",null),checkEncoded=prefs.getString("check",null);
        if(saltEncoded==null||checkEncoded==null)throw new IOException("PIN verifier unavailable");
        byte[] salt=Base64.decode(saltEncoded,Base64.NO_WRAP),expected=Base64.decode(checkEncoded,Base64.NO_WRAP);
        if(salt.length!=24||expected.length!=32)throw new IOException("Malformed PIN verifier");
        byte[] actual=keyedVerifier(pin,salt,false);
        try{
            if(MessageDigest.isEqual(actual,expected)){
                if(!clearAttempts(prefs.edit()).commit())throw new IOException("Could not record PIN result");return true;
            }
            int failures=Math.min(50,prefs.getInt("failures",0)+1);long delay=delay(failures);
            if(!prefs.edit().putInt("failures",failures).putInt("blocked_boot",boot())
                .putLong("blocked_wall",System.currentTimeMillis()+delay).putLong("blocked_elapsed",SystemClock.elapsedRealtime()+delay).commit())
                throw new IOException("Could not record PIN attempt");
            return false;
        }finally{Arrays.fill(actual,(byte)0);Arrays.fill(expected,(byte)0);}
    }
    private static SharedPreferences.Editor clearAttempts(SharedPreferences.Editor edit){
        return edit.remove("failures").remove("blocked_boot").remove("blocked_wall").remove("blocked_elapsed");
    }
    private static byte[] keyedVerifier(char[] pin,byte[] salt,boolean allowCreate)throws Exception{
        KeyStore keys=KeyStore.getInstance("AndroidKeyStore");keys.load(null);
        SecretKey key=(SecretKey)keys.getKey(PEPPER_ALIAS,null);
        if(key==null&&allowCreate){
            KeyGenerator factory=KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_HMAC_SHA256,"AndroidKeyStore");
            factory.init(new KeyGenParameterSpec.Builder(PEPPER_ALIAS,KeyProperties.PURPOSE_SIGN|KeyProperties.PURPOSE_VERIFY)
                .setDigests(KeyProperties.DIGEST_SHA256).setKeySize(256).build());key=factory.generateKey();
        }
        if(key==null)throw new IOException("Missing Android Keystore verifier key");
        PBEKeySpec spec=new PBEKeySpec(pin,salt,260_000,256);byte[] stretched=null;
        try{
            stretched=SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded();
            Mac mac=Mac.getInstance("HmacSHA256");mac.init(key);return mac.doFinal(stretched);
        }finally{spec.clearPassword();if(stretched!=null)Arrays.fill(stretched,(byte)0);}
    }
}
