# MustDesk Kurulum Kılavuzu (Aşama 1)

Bu kurulumda üç parça var:
- Ofisteki sunucu
- Müşteri bilgisayarları
- Teknisyen bilgisayarları

```
 Müşteri PC (ID: ABC_Muhasebe1) ──┐
                                   ├──►  Sunucu destek.mustdesk.com.tr
 Teknisyen PC (giriş yapmış) ──────┘      hbbs  : 21115-21116  (ID / bağlantı kurma)
                                          hbbr  : 21117        (aktarma)
                                          API   : 21114        (ortak adres defteri + web panel)
```

## 1. Sunucu

1. `sunucu` ve `istemci` klasörlerini sunucuya aynı üst klasör içinde kopyalayın.
2. `sunucu\Sunucu-Kur.bat` dosyasına çift tıklayın ve yönetici iznini onaylayın.
3. Program dış adresi soracak:
   - **Ofis dışındaki müşterilere bağlanacaksanız** ofisin sabit IP'sini veya DDNS adresini yazın (ör. `destek.firmaniz.com`).
   - Sadece ofis ağında deneme yapacaksanız boş bırakın.
4. Kurulum bitince bilgiler `C:\MustDesk-Sunucu\BILGILER.txt` dosyasına yazılır. Web panel şifresi de bu dosyada. Dosyayı sadece yöneticiler açabilir.

Sunucu Windows açılışında kendiliğinden başlar, çökerse 1 dakika içinde yeniden başlar. Durumunu kontrol etmek için:
Görev Zamanlayıcı → `MustDesk` klasörü.

### Modem ayarı (internetten erişim için şart)
Modem veya router'da şu portları sunucu makinesinin yerel IP adresine yönlendirin (sunucuda `ipconfig` komutu gösterir):

| Protokol | Port |
|---|---|
| TCP | 443, 21115, 21116, 21117 |
| UDP | 21116 |

**21114** portunu yönlendirmeyin. Bu port şifresiz HTTP'dir; yalnızca sunucunun kendi içinde kullanılır.

Sunucu makinesinin IP'si değişmemeli. Modemde bu makineye DHCP rezervasyonu yapın. Makine uyku moduna geçmemeli.

### Alan adı (sabit IP yoksa)
İnternetin IP'si değişiyorsa `sunucu\AlanAdi-Kur.bat` dosyasını çalıştırın. Cloudflare API anahtarını sorar ve alan adını 5 dakikada bir güncel IP'ye bağlar. Sabit IP'li sunucuda gerekmez.

### HTTPS (parolasız bağlantı için şart)
1. Modemde **TCP 443** portunun sunucu makinesine yönlendirildiğini kontrol edin.
2. `sunucu\HTTPS-Kur.bat` dosyasını çalıştırın ve alan adını onaylayın (ör. `destek.mustdesk.com.tr`).
3. Panel artık `https://<alan adı>/_admin/` adresinden açılır. Sertifika ücretsizdir ve kendiliğinden yenilenir.

Müşteri programı şifresini teknisyen listesine yalnızca HTTPS ile gönderir. HTTPS yoksa müşteri listeye yine düşer, ama bağlanırken şifre sorulur.

Modemde eskiden kalma bir **TCP 21114** yönlendirmesi varsa kaldırın; açık kalırsa panel şifreleri ağda açık metin gidebilir.

### Güncelleme
`Sunucu-Kur.bat` dosyasını tekrar çalıştırmak paneli son sürüme günceller. Sunucu anahtarı, müşteri listesi ve yönetici şifresi korunur.

## 2. Teknisyen hesapları

1. Tarayıcıda `https://destek.mustdesk.com.tr/_admin/` adresini açın ve `admin` kullanıcısıyla giriş yapın.
2. **Teknisyen Hesapları** sayfasında her teknisyen için ayrı bir hesap açın.
3. **Ana Sayfa** listeyi göremeyen teknisyenleri yazar. Yanındaki **Paylaş** düğmesine basıp müşteri listesini ekiple paylaşın.
4. Her teknisyenin bilgisayarında `istemci\Teknisyen-Kurulum.bat` dosyasını çalıştırın. Klasörde `MustDesk-Teknik-x.y.z-x86_64.exe` bulunmalı. Bu program sadece bağlantı başlatır; teknisyenler birbirine bağlanamaz.
5. Teknisyen programda kendi hesabıyla giriş yapar. Program **Müşteriler** sekmesiyle açılır. Listeye kim ne eklerse diğerleri de güncel halini görür.

## 3. Müşteri kurulumu

1. `istemci` klasörünü müşteriye USB ile ya da ilk desteği verirken kopyalayın. Klasörde `ayarlar.ini` dosyası bulunmalı.
   - Klasörde müşteri programı `MustDesk-x.y.z-x86_64.exe` bulunmalı. Bu program sadece bağlantı kabul eder.
2. `Musteri-Kurulum.bat` dosyasına çift tıklayın.
3. Program firma adını ve bilgisayar adını sorar, sonra ID önerir. Örnek: `ABC_Muhasebe1`.
4. Ekranda **ID** ve **şifre** görünür. Bilgisayar birkaç saniye içinde **"Musteriler"** listesine "Firma - Bilgisayar" adıyla ve firma etiketiyle kendiliğinden eklenir.
   - Bu liste yoksa kendiliğinden açılır. Adını değiştirmeyin. Teknisyenlerin görmesi için bir kez paylaşılması yeterlidir.
   - Müşteri programında ayarlar gizlidir; müşteri sadece ID'sini görür.

Müşteri aradığında: **Müşteriler** sekmesinde firmayı bulun ve bilgisayara çift tıklayın. Bağlantı şifre sorulmadan kurulur.
Dosya aktarımı için kişiye sağ tıklayıp **Dosya Aktarımı** seçeneğini kullanın.

### ID kuralları
- Harfle başlamalı, 6–16 karakter olmalı. Sadece harf, rakam ve `_` kullanılabilir.
- Türkçe karakterler otomatik çevrilir (ş→s, ğ→g …). Boşluklar `_` olur.
- Aynı ID iki bilgisayarda kullanılamaz. Bu durumda betik uyarır ve başka bir ID ister.

## Bilinen sınırlar
- Sunucu adresini bilen biri, sahte bir cihazı "Musteriler" listesine ekletebilir. Listede tanımadığınız bir kayıt görürseniz panelden silin.

## Lisans
MustDesk, AGPL-3.0 lisanslı açık kaynak RustDesk ve rustdesk-api üzerine kuruludur. Lisans gereği programın
"Hakkında" sayfasında küçük bir lisans satırı durur ve değiştirilmiş kaynak kodu GitHub'da açık tutulur.
