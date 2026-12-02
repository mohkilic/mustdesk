import 'package:flutter/material.dart';

// MustDesk: explanations shown behind the "i" icon next to settings titles and options,
// keyed by the untranslated label the settings page passes to translate().
const Map<String, String> _kMustDeskInfo = {
  // Section titles
  'Account':
      'Firma sunucusundaki kullanıcı hesabınız. Giriş yapınca ortak müşteri listesi (adres defteri) açılır.',
  'Language': 'Programın arayüz dili.',
  'Theme': 'Açık, koyu ya da Windows ayarını izleyen görünüm.',
  'Service':
      'Arka planda çalışan MustDesk servisi. Durdurulursa bu bilgisayara bağlanılamaz.',
  'Security':
      'Bu bilgisayara kimin, hangi yöntemle ve hangi izinlerle bağlanabileceği.',
  'Permissions':
      'Bağlanan kişinin bu bilgisayarda neler yapabileceği: klavye-fare, pano, dosya, ses vb.',
  'Password':
      'Bağlantı şifresi. Tek kullanımlık şifre her oturumda değişir, kalıcı şifre gözetimsiz erişim içindir.',
  'ID': 'Bu bilgisayarın bağlantı kimliği. Teknisyen bu kimlikle bağlanır.',
  '2FA':
      'İki adımlı doğrulama: şifreye ek olarak telefondaki doğrulama kodu istenir.',
  'Recording': 'Uzak oturumların video olarak kaydedilmesi.',
  'Hardware Codec':
      'Görüntüyü ekran kartıyla sıkıştırır. İşlemci yükünü azaltır, görüntüyü akıcılaştırır.',
  'Audio Input Device': 'Uzak tarafa hangi sesin gönderileceği.',
  'Default View Style':
      'Uzak ekranın pencereye sığdırılması ya da gerçek boyutunda gösterilmesi.',
  'Default Scroll Style': 'Uzak ekran pencereden büyükse nasıl kaydırılacağı.',
  'Default Image Quality':
      'Görüntü kalitesi ile bağlantı hızı arasındaki denge. Yavaş internette "Hızlı" seçin.',
  'Default Codec': 'Görüntü sıkıştırma biçimi. Emin değilseniz "Otomatik" bırakın.',
  'Default trackpad speed': 'Dokunmatik yüzeyle kaydırma hızı.',
  'Other Default Options': 'Her yeni bağlantıda başlangıçta kullanılacak ayarlar.',
  'Keyboard mode':
      'Tuşların uzak bilgisayara nasıl iletileceği. Sorun yoksa varsayılanı bırakın.',
  'Keyboard shortcuts': 'Oturum sırasında kullanılabilecek kısayol tuşları.',
  'Incoming Print Jobs': 'Uzak bilgisayardan bu bilgisayara gönderilen yazdırma işleri.',
  'Outgoing Print Jobs': 'Bu bilgisayardan uzak bilgisayara gönderilen yazdırma işleri.',
  'Other': 'Diğer genel ayarlar.',
  'Wayland': 'Linux Wayland masaüstü ile ilgili ayarlar.',
  // Options
  'Enable keyboard shortcuts in remote session':
      'Kısayol tuşları uzak bilgisayarda da çalışır.',
  'Enable TCP hole punching':
      'Doğrudan bağlantı kurmayı TCP ile de dener. Bağlantı sunucu üzerinden gitmez, daha hızlı olur.',
  'Enable UDP hole punching':
      'Doğrudan bağlantı kurmayı UDP ile dener. Çoğu ağda en hızlı yöntemdir.',
  'Enable IPv6 P2P connection': 'IPv6 destekleyen ağlarda doğrudan bağlantı dener.',
  'Enable WebRTC P2P connection':
      'Doğrudan bağlantı için WebRTC yöntemini de dener.',
  'Enable hardware codec':
      'Görüntüyü ekran kartıyla sıkıştırır. Görüntüde bozulma olursa kapatın.',
  'Adaptive bitrate':
      'İnternet hızına göre görüntü kalitesini otomatik ayarlar.',
  'Automatically record incoming sessions':
      'Bu bilgisayara yapılan her bağlantıyı otomatik kaydeder.',
  'Automatically record outgoing sessions':
      'Sizin başlattığınız her bağlantıyı otomatik kaydeder.',
  'Confirm before closing multiple tabs':
      'Birden çok oturum açıkken pencereyi kapatmadan önce onay ister.',
  'Open connection in new tab':
      'Her bağlantı ayrı pencere yerine aynı penceredeki yeni sekmede açılır.',
  'Sync clipboard between sessions':
      'Kopyaladığınız metin açık oturumlar arasında paylaşılır.',
  'Show monitor switch button on the main toolbar':
      'Uzak bilgisayarda birden çok ekran varsa ekran değiştirme düğmesini gösterir.',
  'Show on the minimized toolbar':
      'Küçültülmüş araç çubuğunda da gösterilir.',
  'Reuse one connection for port forwarding':
      'Port yönlendirmede her seferinde yeni bağlantı açmak yerine mevcut olanı kullanır.',
  'Pass-through to remote': 'Tuşlar bu bilgisayar yerine uzak bilgisayara gönderilir.',
  'Enable Unicode input': 'Özel karakterleri (ç, ş, ğ vb.) doğrudan gönderir.',
  'Capture screen using DirectX':
      'Ekranı DirectX ile yakalar. Oyun ya da video oynayan ekranlarda daha iyi sonuç verir.',
  'Remove wallpaper during incoming sessions':
      'Bağlantı süresince masaüstü arka planını kaldırır, görüntü daha hızlı gelir.',
  'Deny LAN discovery':
      'Bu bilgisayarın yerel ağdaki diğer bilgisayarlarca bulunmasını engeller.',
  'Enable direct IP access':
      'Sunucu olmadan IP adresiyle doğrudan bağlanmaya izin verir. Genelde kapalı kalmalı.',
  'Enable audio': 'Uzak bilgisayarın sesi bağlanan tarafa iletilir.',
  'Enable camera': 'Bağlanan kişi bu bilgisayarın kamerasını görebilir.',
  'Enable clipboard': 'Kopyala-yapıştır iki bilgisayar arasında çalışır.',
  'Enable terminal': 'Bağlanan kişi komut satırı (terminal) açabilir.',
  'Enable blocking user input':
      'Bağlanan kişi bu bilgisayarın klavye ve faresini geçici olarak kilitleyebilir.',
  'Enable remote configuration modification':
      'Bağlanan kişi bu bilgisayardaki MustDesk ayarlarını değiştirebilir.',
  'Check for software update on startup':
      'Program açılırken yeni sürüm olup olmadığını kontrol eder.',
  'Auto update': 'Yeni sürüm çıkınca otomatik kurar.',
  'keep-awake-during-incoming-sessions-label':
      'Bağlantı süresince bu bilgisayarın uyku moduna geçmesini engeller.',
  'keep-awake-during-outgoing-sessions-label':
      'Siz bağlıyken bu bilgisayarın uyku moduna geçmesini engeller.',
  'allow-only-conn-window-open-tip':
      'Bağlantıya yalnızca MustDesk penceresi açıkken izin verilir.',
  'note-at-conn-end-tip':
      'Bağlantı bitince oturum hakkında not yazmanızı ister.',
  'auto-print-tip':
      'Gelen yazdırma işleri sorulmadan varsayılan yazıcıdan basılır.',
};

/// The "i" icon for [label]; an empty box when the label has no explanation.
Widget mustdeskInfoIcon(String label) {
  final info = _kMustDeskInfo[label];
  if (info == null) {
    return const SizedBox.shrink();
  }
  return Tooltip(
    message: info,
    preferBelow: false,
    waitDuration: const Duration(milliseconds: 200),
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 6),
      child: Icon(Icons.info_outline, size: 16, color: Colors.grey),
    ),
  );
}
