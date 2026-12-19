package com.yayalin.savemoneykid;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.util.AtomicFile;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URI;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.time.DateTimeException;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** Read-only public website offers, independent of the catalog and the private ledger. */
final class SiteEvents {
    static final String ENDPOINT = "https://deals.yayalin.com/api/public/events";
    static final ZoneId TAIPEI = ZoneId.of("Asia/Taipei");
    private static final int MAX_BYTES = 8_000_000;
    private static final long MAX_AGE = 3600_000;
    private static final Pattern DATED = Pattern.compile("(?:(\\d{4})(?:[-/.]|年))?(\\d{1,2})(?:[-/.]|月)(\\d{1,2})日?");
    private static final Pattern LINK = Pattern.compile("https?://[^\\s<>]+", Pattern.CASE_INSENSITIVE);

    static final class Offer {
        final String id, title, badge, label, summary, content, source;
        final LocalDate date;
        final boolean restricted;
        Offer(JSONObject row, int year) {
            title = string(row, "title"); label = string(row, "eventDate");
            String apiId = string(row, "id"); id = apiId.isEmpty() ? title + "|" + label : apiId;
            String foundBadge = string(row, "badge"); badge = foundBadge.isEmpty() ? "活動情報" : foundBadge;
            summary = string(row, "summary"); content = string(row, "content"); date = parseDate(label, year);
            source = safeLink(string(row, "linkUrl"));
            restricted=LocalAgeGate.restricted(row)||LocalAgeGate.restrictedText(title,badge,summary,content);
        }
        String sourceFrom(String plain) {
            for (String raw : plain.split("\\R")) {
                if (!raw.trim().startsWith("來源")) continue;
                Matcher m = LINK.matcher(raw);
                if (m.find()) {
                    String found = safeLink(m.group());
                    if (found != null) return found;
                }
            }
            return source;
        }
    }
    private final File file;
    private List<Offer> offers = Collections.emptyList();
    private long fetched;
    private boolean ready, fetching, failed;
    SiteEvents(Context context) { file = new File(context.getFilesDir(), "public-events-v1.json"); }
    List<Offer> offers() { return offers; }
    boolean ready() { return ready; }
    boolean fetching() { return fetching; }
    boolean failed() { return failed; }
    Offer find(String id) { for (Offer offer : offers) if (offer.id.equals(id)) return offer; return null; }
    boolean load() {
        if (!file.isFile()) return false;
        try (InputStream in = new AtomicFile(file).openRead()) {
            offers = parse(read(in), LocalDate.now(TAIPEI).getYear()); ready = true; fetched = file.lastModified();
            return true;
        } catch (Exception ignored) { return false; }
    }
    void refresh(boolean force, Runnable change) {
        if (Sync.isTest() || fetching || (!force && ready && System.currentTimeMillis() - fetched < MAX_AGE)) return;
        fetching = true; failed = false;
        new Thread(() -> {
            List<Offer> next = null;
            HttpURLConnection connection = null;
            try {
                connection = (HttpURLConnection) new URL(ENDPOINT).openConnection();
                connection.setInstanceFollowRedirects(false); connection.setUseCaches(false);
                connection.setConnectTimeout(8000); connection.setReadTimeout(15000);
                if (connection.getResponseCode() != 200) throw new IOException();
                byte[] data;
                try (InputStream in = connection.getInputStream()) { data = read(in); }
                next = parse(data, LocalDate.now(TAIPEI).getYear());
                AtomicFile atomic = new AtomicFile(file);
                FileOutputStream out = null;
                try { out = atomic.startWrite(); out.write(data); atomic.finishWrite(out); }
                catch (IOException ignored) { if (out != null) atomic.failWrite(out); }
            } catch (Exception ignored) { /* Keep the last good public snapshot. */ }
            finally { if (connection != null) connection.disconnect(); }
            List<Offer> result = next;
            new Handler(Looper.getMainLooper()).post(() -> {
                fetching = false; failed = result == null;
                if (result != null) { offers = result; ready = true; fetched = System.currentTimeMillis(); }
                change.run();
            });
        }, "smk-public-offers").start();
    }
    private static byte[] read(InputStream in) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream(); byte[] buf = new byte[16384]; int count;
        while ((count = in.read(buf)) != -1) {
            if (out.size() + count > MAX_BYTES) throw new IOException("Public offer response too large");
            out.write(buf, 0, count);
        }
        return out.toByteArray();
    }
    static List<Offer> parse(byte[] data, int year) throws JSONException {
        JSONArray events = new JSONObject(new String(data, StandardCharsets.UTF_8)).getJSONArray("events");
        ArrayList<Offer> rows = new ArrayList<>();
        java.util.HashSet<String> seen = new java.util.HashSet<>();
        for (int i = 0; i < events.length(); i++) {
            JSONObject row = events.optJSONObject(i);
            if (row == null) continue;
            Offer offer = new Offer(row, year);
            if (!offer.title.isEmpty() && seen.add(offer.id)) rows.add(offer);
        }
        if (events.length() > 0 && rows.isEmpty()) throw new JSONException("No readable offers");
        rows.sort(Comparator.comparing(o -> o.date, Comparator.nullsLast(Comparator.naturalOrder())));
        return Collections.unmodifiableList(rows);
    }
    static LocalDate parseDate(String text, int fallbackYear) {
        Matcher m = DATED.matcher(text.trim()); if (!m.matches()) return null;
        try {
            return LocalDate.of(m.group(1) == null ? fallbackYear : Integer.parseInt(m.group(1)),
                                Integer.parseInt(m.group(2)), Integer.parseInt(m.group(3)));
        } catch (DateTimeException | NumberFormatException ignored) { return null; }
    }
    static String safeLink(String value) {
        try {
            URI uri = URI.create(value); String protocol = uri.getScheme();
            if (protocol != null && (protocol.equalsIgnoreCase("https") || protocol.equalsIgnoreCase("http"))
                    && uri.getHost() != null && uri.getUserInfo() == null) return uri.toASCIIString();
        } catch (IllegalArgumentException ignored) { }
        return null;
    }
    private static String string(JSONObject row, String key) { return row.isNull(key) ? "" : row.optString(key).trim(); }
}
