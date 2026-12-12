# HaliSaha 3D — Pro Arena (Godot 4)

3D stilize (low-poly) futbol oyunu: **14'lü (7v7) & 10'lu (5v5) IP Çok Oyunculu Odalar**, **1v1 Karşılıklı Takım Maçları**, **3D Karakter Oluşturucu** ve **11v11 Klasik Milli/Kulüp Maçları**.

## Nasıl Çalıştırılır?
1. **Godot 4** (4.8+) uygulamasında `project.godot` dosyasını açın.
2. İlk kez veya güncelleme sonrası üst menüden **Proje → Geçerli Projeyi Yeniden Yükle** yapın.
3. **F5** (Çalıştır) tuşuna basıp oyuna girin.

## IP ile Çok Oyunculu Oda Nasıl Oynanır?
- Ana menüde **`IP COK OYUNCULU ODALAR`** butonuna tıklayın.
- **Oda Kur (Host):** `14'lü Oda (7v7 - Herkes 1 Oyuncu)`, `10'lu Oda (5v5 - Herkes 1 Oyuncu)` veya `1v1 Karşılıklı Takım Maçı` seçin, **Odayı Kur** deyin ve görünen yerel IP adresinizi arkadaşlarınıza verin.
- **Odaya Katıl (Join):** Arkadaşınızın IP adresini + Port (`7777`) girip **Odaya Katıl** deyin. *(Aynı bilgisayarda 2 pencere açıp test etmek için `127.0.0.1` yazabilirsiniz!)*
- Lobi ekranında takımınızı ve mevkini (`FWD / MID / DEF / GK`) seçin; eksik kalan yerler otomatik yapay zekâ ile tamamlanır.

## Kontroller
| Tuş | İşlev |
| --- | --- |
| `W A S D` veya Ok Tuşları | Hareket (Kamera açısına göre otomatik yönlenir) |
| `Shift` | Depar (Enerji/Stamina kullanır) |
| `Space` (Basılı tut ve bırak) | Güç ayarlı Şut *(defanstayken kaleci uçuşu / kayarak top kapma)* |
| `E` veya `J` | **Hedef Kilidiyle Kısa Pas** *(top arkadaşındaysa **Pas İste!**)* |
| `Q` veya `K` | **Hedef Kilidiyle Havadan Pas / Ara Pas** |
| `F` | **Kayarak Top Kapma (Slide Tackle)** — alçak kayma + çim/toz efekti |
| `V` veya `R` | **360° Rulet Çalım (Skill Move)** |
| `C` | Kamera Değiştir (**Pro 3. Şahıs** ↔ **Broadcast TV**) |
| `M` | Stadyum Seslerini Aç / Kapat |
| `Tab` | Oyuncu Değiştir *(Takım Kontrolü / 11v11 / 1v1 modlarında)* |
| `ESC` veya Sağ Üst Buton | Duraklatma / **Maçtan Çık** |
