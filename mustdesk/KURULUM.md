# MustDesk Kurulum Kılavuzu (Aşama 1)

Bu kurulumda üç parça var:
- Ofisteki sunucu
- Müşteri bilgisayarları
- Teknisyen bilgisayarları

```
 Müşteri PC (ID: ABC_Muhasebe1) ──┐
                                   ├──►  Ofis sunucusu 192.168.10.216
 Teknisyen PC (giriş yapmış) ──────┘      hbbs  : 21115-21116  (ID / bağlantı kurma)
                                          hbbr  : 21117        (aktarma)
                                          API   : 21114        (ortak adres defteri + web panel)
```

## 1. Sunucu (192.168.10.216)

1. `sunucu` ve `istemci` klasörlerini sunucuya aynı üst klasör içinde kopyalayın.
2. `sunucu\Sunucu-Kur.bat` dosyasına çift tıklayın ve yönetici iznini onaylayın.
3. Program dış adresi soracak:
   - **Ofis dışındaki müşterilere bağlanacaksanız** ofisin sabit IP'sini veya DDNS adresini yazın (ör. `destek.firmaniz.com`).
   - Sadece ofis ağında deneme yapacaksanız boş bırakın.
4. Kurulum bitince bilgiler `C:\MustDesk-Sunucu\BILGILER.txt` dosyasına yazılır. Web panel şifresi de bu dosyada. Dosyayı sadece yöneticiler açabilir.

Sunucu Windows açılışında kendiliğinden başlar, çökerse 1 dakika içinde yeniden başlar. Durumunu kontrol etmek için:
Görev Zamanlayıcı → `MustDesk` klasörü.

### Modem ayarı (internetten erişim için şart)
Modem veya router'da şu portları **192.168.10.216** adresine yönlendirin:

| Protokol | Port |
|---|---|
| TCP | 21114, 21115, 21116, 21117 |
| UDP | 21116 |

Sunucu makinesinin IP'si değişmemeli. Modemde bu makineye DHCP rezervasyonu yapın. Makine uyku moduna geçmemeli.

## 2. Teknisyen hesapları

1. Tarayıcıda `http://<sunucu>:21114/_admin/` adresini açın ve `admin` kullanıcısıyla giriş yapın.
2. Her teknisyen için ayrı bir kullanıcı oluşturun.
3. Ortak müşteri listesi için bir adres defteri açın ve teknisyenlerle paylaşın. Gerekirse paylaşımlı grup oluşturun.
4. Her teknisyenin bilgisayarında `istemci\Teknisyen-Kurulum.bat` dosyasını çalıştırın. Klasörde `MustDesk-Teknik-x.y.z-x86_64.exe` bulunmalı. Bu program sadece bağlantı başlatır; teknisyenler birbirine bağlanamaz.
5. Teknisyen programda kendi hesabıyla giriş yapar. Listeye kim ne eklerse diğerleri de güncel halini görür.

## 3. Müşteri kurulumu

1. `istemci` klasörünü müşteriye USB ile ya da ilk desteği verirken kopyalayın. Klasörde `ayarlar.ini` dosyası bulunmalı.
   - Klasörde müşteri programı `MustDesk-x.y.z-x86_64.exe` bulunmalı. Bu program sadece bağlantı kabul eder.
2. `Musteri-Kurulum.bat` dosyasına çift tıklayın.
3. Program firma adını ve bilgisayar adını sorar, sonra ID önerir. Örnek: `ABC_Muhasebe1`.
4. Ekranda **ID** ve **şifre** görünür. Bilgisayar "Firma - Bilgisayar" adıyla ve firma etiketiyle sunucuya bildirilir. Şifreyi not alın; listeye otomatik ekleme panel güncellemesiyle birlikte gelecek.

Müşteri aradığında: Adres defterinde firmayı bulun ve çift tıklayın. Bağlantı onay beklemeden kurulur.
Dosya aktarımı için kişiye sağ tıklayıp **Dosya Aktarımı** seçeneğini kullanın.

### ID kuralları
- Harfle başlamalı, 6–16 karakter olmalı. Sadece harf, rakam ve `_` kullanılabilir.
- Türkçe karakterler otomatik çevrilir (ş→s, ğ→g …). Boşluklar `_` olur.
- Aynı ID iki bilgisayarda kullanılamaz. Bu durumda betik uyarır ve başka bir ID ister.

## Bilinen sınırlar (Aşama 1)
- Program penceresinde ve görev çubuğunda henüz **"RustDesk"** adı görünür. MustDesk adı ve M logosu Aşama 2'de, istemci kaynak koddan yeniden derlenince gelecek (`logo\mustdesk-logo.svg` hazır).
- Web panel yalnızca İngilizce ve Çince destekliyor.
- Bağlantılar şifreli, ancak web panel HTTP üzerinden çalışıyor. İnternete açmadan önce HTTPS için ters vekil (ör. Caddy) kurulması önerilir.

## Lisans
RustDesk ve rustdesk-api AGPL-3.0 lisanslı. Değiştirilmemiş programı kullanmak serbest. Kaynak kodu değiştirip
dağıtırsanız (Aşama 2), değişikliklerin kaynak kodunu programı alanlara sunmanız gerekir.
