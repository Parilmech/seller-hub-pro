#!/usr/bin/env bash
set -euo pipefail

mkdir -p .github/workflows
mkdir -p app/src/main/res/values
mkdir -p app/src/main/java/com/paril/sellerhub

cat <<'EOF' > .github/workflows/build.yml
name: Build Seller Hub APK
on:
  workflow_dispatch:
  push:
    branches: [ "main" ]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: "17"
      - uses: android-actions/setup-android@v3
      - name: Grant execute permission for gradlew
        run: chmod +x gradlew || true
      - name: Build Debug APK
        run: gradle assembleDebug --stacktrace
      - uses: actions/upload-artifact@v4
        with:
          name: SellerHub-Pro-APK
          path: "**/*.apk"
EOF

cat <<'EOF' > settings.gradle.kts
pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}
dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}
rootProject.name = "SellerHubPro"
include(":app")
EOF

cat <<'EOF' > build.gradle.kts
plugins {
    id("com.android.application") version "8.5.2" apply false
    id("org.jetbrains.kotlin.android") version "1.9.24" apply false
}
EOF

cat <<'EOF' > gradle.properties
org.gradle.jvmargs=-Xmx2048m -Dfile.encoding=UTF-8
android.useAndroidX=true
android.nonTransitiveRClass=true
EOF

cat <<'EOF' > app/proguard-rules.pro
# keep rules
EOF

cat <<'EOF' > app/build.gradle.kts
plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.paril.sellerhub"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.paril.sellerhub"
        minSdk = 24
        targetSdk = 34
        versionCode = 1
        versionName = "1.0.0"
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions {
        jvmTarget = "17"
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("com.google.android.material:material:1.12.0")
}
EOF

cat <<'EOF' > app/src/main/AndroidManifest.xml
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android">

    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />

    <application
        android:allowBackup="true"
        android:label="Seller Hub Pro"
        android:supportsRtl="true"
        android:theme="@style/Theme.Material3.DayNight.NoActionBar"
        android:usesCleartextTraffic="true">
        <activity
            android:name=".MainActivity"
            android:exported="true"
            android:configChanges="orientation|screenSize|keyboardHidden">
            <intent-filter>
                <action android:name="android.intent.action.MAIN" />
                <category android:name="android.intent.category.LAUNCHER" />
            </intent-filter>
        </activity>
    </application>
</manifest>
EOF

cat <<'EOF' > app/src/main/res/values/strings.xml
<resources>
    <string name="app_name">Seller Hub Pro</string>
</resources>
EOF

cat <<'EOF' > app/src/main/java/com/paril/sellerhub/MainActivity.kt
package com.paril.sellerhub

import android.annotation.SuppressLint
import android.app.DownloadManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Bundle
import android.os.Environment
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.webkit.*
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import org.json.JSONArray
import org.json.JSONObject

data class SellerAccount(
    val id: String,
    val name: String,
    val platform: String,
    val url: String,
    val accentColor: Int
)

class MainActivity : AppCompatActivity() {

    private val accounts = listOf(
        SellerAccount("m1", "Meesho 01", "MEESHO", "https://supplier.meesho.com/", Color.parseColor("#9F2089")),
        SellerAccount("m2", "Meesho 02", "MEESHO", "https://supplier.meesho.com/", Color.parseColor("#9F2089")),
        SellerAccount("m3", "Meesho 03", "MEESHO", "https://supplier.meesho.com/", Color.parseColor("#9F2089")),
        SellerAccount("m4", "Meesho 04", "MEESHO", "https://supplier.meesho.com/", Color.parseColor("#9F2089")),
        SellerAccount("f1", "Flipkart 01", "FLIPKART", "https://seller.flipkart.com/", Color.parseColor("#2874F0")),
        SellerAccount("f2", "Flipkart 02", "FLIPKART", "https://seller.flipkart.com/", Color.parseColor("#2874F0")),
        SellerAccount("f3", "Flipkart 03", "FLIPKART", "https://seller.flipkart.com/", Color.parseColor("#2874F0")),
        SellerAccount("f4", "Flipkart 04", "FLIPKART", "https://seller.flipkart.com/", Color.parseColor("#2874F0"))
    )

    private lateinit var rootContainer: FrameLayout
    private lateinit var dashboardView: ScrollView
    private lateinit var workspaceView: LinearLayout
    private lateinit var otpVaultView: ScrollView

    private lateinit var webView: WebView
    private lateinit var workspaceTitle: TextView
    private lateinit var progressBar: ProgressBar

    private var activeFilter = "ALL"
    private var currentAccount: SellerAccount? = null
    private val otpPrefs by lazy { getSharedPreferences("seller_hub_otps", Context.MODE_PRIVATE) }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val outerLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#F4F6F9"))
        }

        rootContainer = FrameLayout(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
        }

        dashboardView = buildDashboardView()
        otpVaultView = buildOtpVaultView()
        workspaceView = buildWorkspaceView()

        rootContainer.addView(dashboardView)
        rootContainer.addView(otpVaultView)
        rootContainer.addView(workspaceView)

        showTab("DASHBOARD")

        val bottomNav = buildBottomNav()
        outerLayout.addView(rootContainer)
        outerLayout.addView(bottomNav)

        setContentView(outerLayout)
    }

    private fun showTab(tab: String) {
        dashboardView.visibility = if (tab == "DASHBOARD") View.VISIBLE else View.GONE
        otpVaultView.visibility = if (tab == "OTP") View.VISIBLE else View.GONE
        workspaceView.visibility = if (tab == "WORKSPACE") View.VISIBLE else View.GONE

        if (tab == "OTP") {
            refreshOtpList()
        }
    }

    private fun buildBottomNav(): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setBackgroundColor(Color.WHITE)
            elevation = 12f
            setPadding(8, 8, 8, 8)

            val tabs = listOf(
                Triple("Dashboard", "DASHBOARD", Color.parseColor("#0F172A")),
                Triple("Panel OTPs", "OTP", Color.parseColor("#0F766E")),
                Triple("Active Panel", "WORKSPACE", Color.parseColor("#2874F0"))
            )

            tabs.forEach { (label, key, color) ->
                val btn = Button(this@MainActivity).apply {
                    text = label
                    textSize = 13f
                    setTextColor(color)
                    background = null
                    layoutParams = LinearLayout.LayoutParams(0, dp(48), 1f)
                    setOnClickListener {
                        if (key == "WORKSPACE" && currentAccount == null) {
                            openAccount(accounts.first())
                        } else {
                            showTab(key)
                        }
                    }
                }
                addView(btn)
            }
        }
    }

    private fun buildDashboardView(): ScrollView {
        val scroll = ScrollView(this).apply {
            setPadding(dp(16), dp(16), dp(16), dp(16))
        }

        val container = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        val title = TextView(this).apply {
            text = "Seller Hub Pro"
            textSize = 24f
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            setTextColor(Color.parseColor("#0F172A"))
        }
        val subtitle = TextView(this).apply {
            text = "8 Accounts • Common Dispatch & Return OTP Desk"
            textSize = 13f
            setTextColor(Color.parseColor("#64748B"))
            setPadding(0, dp(2), 0, dp(14))
        }
        container.addView(title)
        container.addView(subtitle)

        val kpiRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            weightSum = 3f
        }
        kpiRow.addView(makeKpiCard("Accounts", "8", "#0F172A"))
        kpiRow.addView(makeKpiCard("Saved OTPs", getOtpArray().length().toString(), "#0F766E"))
        kpiRow.addView(makeKpiCard("Labels", "PDF Ready", "#2874F0"))
        container.addView(kpiRow)

        val filterRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            setPadding(0, dp(14), 0, dp(10))
        }
        val gridHolder = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }

        listOf("ALL", "MEESHO", "FLIPKART").forEach { filter ->
            val chip = Button(this).apply {
                text = filter
                textSize = 12f
                val params = LinearLayout.LayoutParams(0, dp(40), 1f).apply {
                    marginEnd = dp(6)
                }
                layoutParams = params
                setOnClickListener {
                    activeFilter = filter
                    renderAccountCards(gridHolder)
                }
            }
            filterRow.addView(chip)
        }
        container.addView(filterRow)

        renderAccountCards(gridHolder)
        container.addView(gridHolder)

        val note = TextView(this).apply {
            text = "Tip: Har account ke andar panel kholne ke baad Return OTP dikhe to top bar se 'Save OTP' dabayein—wo yahan Panel OTPs tab me account-wise pin ho jayega."
            textSize = 12f
            setTextColor(Color.parseColor("#475569"))
            setPadding(dp(12), dp(12), dp(12), dp(12))
            background = roundedBg(Color.parseColor("#E2E8F0"), 12f)
            val lp = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT)
            lp.topMargin = dp(14)
            layoutParams = lp
        }
        container.addView(note)

        scroll.addView(container)
        return scroll
    }

    private fun renderAccountCards(holder: LinearLayout) {
        holder.removeAllViews()
        val filtered = accounts.filter { activeFilter == "ALL" || it.platform == activeFilter }

        var i = 0
        while (i < filtered.size) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                weightSum = 2f
            }
            val left = filtered[i]
            row.addView(makeAccountCard(left))

            if (i + 1 < filtered.size) {
                val right = filtered[i + 1]
                row.addView(makeAccountCard(right))
            } else {
                row.addView(View(this).apply {
                    layoutParams = LinearLayout.LayoutParams(0, 1, 1f)
                })
            }
            holder.addView(row)
            i += 2
        }
    }

    private fun makeAccountCard(account: SellerAccount): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(14), dp(14), dp(14), dp(14))
            background = roundedBg(Color.WHITE, 16f)
            elevation = 3f
            val lp = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                setMargins(dp(4), dp(4), dp(4), dp(8))
            }
            layoutParams = lp

            val badge = TextView(this@MainActivity).apply {
                text = account.platform
                textSize = 10f
                setTextColor(Color.WHITE)
                setPadding(dp(8), dp(2), dp(8), dp(2))
                background = roundedBg(account.accentColor, 8f)
            }
            val name = TextView(this@MainActivity).apply {
                text = account.name
                textSize = 16f
                setTypeface(typeface, android.graphics.Typeface.BOLD)
                setTextColor(Color.parseColor("#0F172A"))
                setPadding(0, dp(8), 0, dp(2))
            }
            val action = TextView(this@MainActivity).apply {
                text = "Open Panel • Orders & OTP →"
                textSize = 12f
                setTextColor(account.accentColor)
            }

            addView(badge)
            addView(name)
            addView(action)

            setOnClickListener { openAccount(account) }
        }
    }

    private fun makeKpiCard(label: String, value: String, accentHex: String): LinearLayout {
        return LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(dp(12), dp(12), dp(12), dp(12))
            background = roundedBg(Color.WHITE, 14f)
            val lp = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginEnd = dp(8)
            }
            layoutParams = lp

            val v = TextView(this@MainActivity).apply {
                text = value
                textSize = 18f
                setTypeface(typeface, android.graphics.Typeface.BOLD)
                setTextColor(Color.parseColor(accentHex))
            }
            val l = TextView(this@MainActivity).apply {
                text = label
                textSize = 11f
                setTextColor(Color.parseColor("#64748B"))
            }
            addView(v)
            addView(l)
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun buildWorkspaceView(): LinearLayout {
        val layout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
        }

        val topBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setBackgroundColor(Color.WHITE)
            setPadding(dp(8), dp(8), dp(8), dp(8))
            elevation = 6f
        }

        val backBtn = Button(this).apply {
            text = "←"
            layoutParams = LinearLayout.LayoutParams(dp(46), dp(42))
            setOnClickListener { showTab("DASHBOARD") }
        }

        workspaceTitle = TextView(this).apply {
            text = "Select Account"
            textSize = 15f
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            setTextColor(Color.parseColor("#0F172A"))
            layoutParams = LinearLayout.LayoutParams(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f).apply {
                marginStart = dp(8)
            }
        }

        val saveOtpBtn = Button(this).apply {
            text = "Save OTP"
            textSize = 12f
            setOnClickListener { currentAccount?.let { promptSaveOtp(it) } }
        }

        val reloadBtn = Button(this).apply {
            text = "↻"
            layoutParams = LinearLayout.LayoutParams(dp(46), dp(42))
            setOnClickListener { webView.reload() }
        }

        topBar.addView(backBtn)
        topBar.addView(workspaceTitle)
        topBar.addView(saveOtpBtn)
        topBar.addView(reloadBtn)

        progressBar = ProgressBar(this, null, android.R.attr.progressBarStyleHorizontal).apply {
            max = 100
            layoutParams = LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, dp(3))
        }

        webView = WebView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f
            )
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.databaseEnabled = true
            settings.loadWithOverviewMode = true
            settings.useWideViewPort = true
            settings.setSupportMultipleWindows(true)
            settings.userAgentString =
                "Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36"

            CookieManager.getInstance().setAcceptCookie(true)
            CookieManager.getInstance().setAcceptThirdPartyCookies(this, true)

            webChromeClient = object : WebChromeClient() {
                override fun onProgressChanged(view: WebView?, newProgress: Int) {
                    progressBar.progress = newProgress
                    progressBar.visibility = if (newProgress < 100) View.VISIBLE else View.GONE
                }
            }

            webViewClient = object : WebViewClient() {
                override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                    return false
                }
            }

            setDownloadListener { url, userAgent, contentDisposition, mimetype, _ ->
                try {
                    val fileName = URLUtil.guessFileName(url, contentDisposition, mimetype)
                    val request = DownloadManager.Request(Uri.parse(url)).apply {
                        addRequestHeader("User-Agent", userAgent)
                        setTitle(fileName)
                        setDescription("Seller Hub Shipping Label")
                        setNotificationVisibility(DownloadManager.Request.VISIBILITY_VISIBLE_NOTIFY_COMPLETED)
                        setDestinationInExternalPublicDir(Environment.DIRECTORY_DOWNLOADS, fileName)
                    }
                    val dm = getSystemService(Context.DOWNLOAD_SERVICE) as DownloadManager
                    dm.enqueue(request)
                    Toast.makeText(this@MainActivity, "Label downloading: $fileName", Toast.LENGTH_SHORT).show()
                } catch (e: Exception) {
                    startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                }
            }
        }

        layout.addView(topBar)
        layout.addView(progressBar)
        layout.addView(webView)
        return layout
    }

    private fun openAccount(account: SellerAccount) {
        currentAccount = account
        workspaceTitle.text = "${account.name} (${account.platform})"
        showTab("WORKSPACE")

        CookieManager.getInstance().flush()
        webView.loadUrl(account.url)
    }

    private fun promptSaveOtp(account: SellerAccount) {
        val input = EditText(this).apply {
            hint = "Enter Return OTP shown in panel (e.g. 482910)"
            inputType = android.text.InputType.TYPE_CLASS_NUMBER
        }
        android.app.AlertDialog.Builder(this)
            .setTitle("Save OTP — ${account.name}")
            .setView(input)
            .setPositiveButton("Save") { _, _ ->
                val code = input.text.toString().trim()
                if (code.isNotEmpty()) {
                    val arr = getOtpArray()
                    val obj = JSONObject().apply {
                        put("account", account.name)
                        put("platform", account.platform)
                        put("otp", code)
                    }
                    arr.put(obj)
                    otpPrefs.edit().putString("items", arr.toString()).apply()
                    Toast.makeText(this, "OTP saved for ${account.name}", Toast.LENGTH_SHORT).show()
                }
            }
            .setNegativeButton("Cancel", null)
            .show()
    }

    private lateinit var otpListContainer: LinearLayout

    private fun buildOtpVaultView(): ScrollView {
        val scroll = ScrollView(this).apply {
            setPadding(dp(16), dp(16), dp(16), dp(16))
        }
        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }

        val heading = TextView(this).apply {
            text = "Panel Return OTP Vault"
            textSize = 20f
            setTypeface(typeface, android.graphics.Typeface.BOLD)
            setTextColor(Color.parseColor("#0F172A"))
        }
        root.addView(heading)

        otpListContainer = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(0, dp(12), 0, 0)
        }
        root.addView(otpListContainer)

        val clearBtn = Button(this).apply {
            text = "Clear All OTPs"
            setOnClickListener {
                otpPrefs.edit().remove("items").apply()
                refreshOtpList()
            }
        }
        root.addView(clearBtn)

        scroll.addView(root)
        refreshOtpList()
        return scroll
    }

    private fun refreshOtpList() {
        if (!::otpListContainer.isInitialized) return
        otpListContainer.removeAllViews()
        val arr = getOtpArray()
        if (arr.length() == 0) {
            otpListContainer.addView(TextView(this).apply {
                text = "Abhi koi OTP save nahi hai. Kisi bhi account panel se 'Save OTP' dabayein."
                setTextColor(Color.parseColor("#64748B"))
            })
            return
        }
        for (i in arr.length() - 1 downTo 0) {
            val item = arr.getJSONObject(i)
            val card = TextView(this).apply {
                text = "${item.optString("account")} (${item.optString("platform")})  →  OTP: ${item.optString("otp")}"
                textSize = 15f
                setPadding(dp(14), dp(12), dp(14), dp(12))
                background = roundedBg(Color.WHITE, 12f)
                val lp = LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT
                ).apply { bottomMargin = dp(8) }
                layoutParams = lp
            }
            otpListContainer.addView(card)
        }
    }

    private fun getOtpArray(): JSONArray {
        val raw = otpPrefs.getString("items", "[]") ?: "[]"
        return try { JSONArray(raw) } catch (_: Exception) { JSONArray() }
    }

    private fun roundedBg(color: Int, radiusDp: Float): GradientDrawable {
        return GradientDrawable().apply {
            setColor(color)
            cornerRadius = dp(radiusDp).toFloat()
        }
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()
    private fun dp(value: Float): Int = (value * resources.displayMetrics.density).toInt()
}
EOF
