package app.strichfit

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

/** Zeigt die Nachrichten, die die App im Voraus geplant hat. Nach einem Neustart des Handys wird der Wecker neu gestellt. */
class Erinnerung : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val alle = JSONArray(ablage(c).getString("liste", "[]"))
        val jetzt = System.currentTimeMillis()
        val rest = JSONArray()
        var dran: Pair<String, String>? = null
        for (n in 0 until alle.length()) {
            val e = alle.getJSONObject(n)
            val z = e.getLong("z")
            if (z > jetzt + 60_000) rest.put(e)
            else if (z > jetzt - 2 * 3_600_000) dran = e.getString("t") to e.getString("x") // Älteres ist überholt
        }
        dran?.let { zeige(c, it.first, it.second) }
        plane(c, rest.toString())
    }

    private fun zeige(c: Context, titel: String, text: String) {
        val m = c.getSystemService(NotificationManager::class.java)
        val b = if (Build.VERSION.SDK_INT >= 26) {
            m.createNotificationChannel(NotificationChannel("training", "StrichFit", NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(c, "training")
        } else {
            @Suppress("DEPRECATION") Notification.Builder(c)
        }
        val auf = PendingIntent.getActivity(c, 0, Intent(c, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        m.notify(1, b.setSmallIcon(R.drawable.uhr).setContentTitle(titel).setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text)).setContentIntent(auf).setAutoCancel(true).build())
    }

    companion object {
        private fun ablage(c: Context) = c.getSharedPreferences("nachrichten", Context.MODE_PRIVATE)

        fun plane(c: Context, liste: String) {
            ablage(c).edit().putString("liste", liste).apply()
            val alle = JSONArray(liste)
            val naechste = (0 until alle.length()).minOfOrNull { alle.getJSONObject(it).getLong("z") }
            val w = c.getSystemService(AlarmManager::class.java)
            // Zwei Wecker für dieselbe Nachricht: der erste ist pünktlicher, der zweite geht auch, wenn das Handy tief schläft.
            val wecker = List(2) { PendingIntent.getBroadcast(c, it, Intent(c, Erinnerung::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT) }
            wecker.forEach(w::cancel)
            if (naechste == null) return
            w.setWindow(AlarmManager.RTC_WAKEUP, naechste, 600_000, wecker[0])
            w.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, naechste, wecker[1])
        }
    }
}
