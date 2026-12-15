![Clipt — Paste what you copied earlier. Ctrl + V opens clipboard history on macOS.](docs/clipt.png)

# Clipt · 拾贴

**复制了新的内容，也能粘贴上一条。** 按 <kbd>Ctrl</kbd> + <kbd>V</kbd> 找回之前复制的文字、链接、图片和文件，<kbd>⌘</kbd> + <kbd>V</kbd> 仍然照常粘贴。

**A lightweight clipboard history for Mac.** Press <kbd>Ctrl</kbd> + <kbd>V</kbd> to find something you copied earlier. Your usual <kbd>⌘</kbd> + <kbd>V</kbd> still pastes the latest item.

**[下载 Mac 通用版 · Download for Intel & Apple silicon](https://github.com/henwanla/clipt/releases/latest/download/Clipt-macOS-universal.zip)** · [正式版本 / Releases](https://github.com/henwanla/clipt/releases) · [中文使用指南](docs/guide.zh-CN.md) · [English guide](docs/guide.en.md) · [Build locally](#build)

**macOS 14+** · Universal 2 (`x86_64` + `arm64`) · **App UI:** 简体中文 / 繁體中文 / English / 日本語

一个 ZIP，解压后将「拾贴」拖到「应用程序」。1.0 用户请先退出旧版，再手动替换。应用采用临时签名，未经 Apple 公证。<br>
One ZIP for both chips. Quit the old version, unzip and move **拾贴.app** to Applications. Ad hoc signed, not notarized by Apple.

<a name="languages"></a>

## 阅读语言 · Languages

[简体中文](#zh-cn) · [English](#en) · [繁體中文](#zh-tw) · [日本語](#ja) · [한국어](#ko) · [Español](#es)<br>
[Français](#fr) · [Deutsch](#de) · [Português](#pt) · [Italiano](#it) · [Nederlands](#nl) · [Polski](#pl)<br>
[Русский](#ru) · [Українська](#uk) · [Türkçe](#tr) · [العربية](#ar) · [فارسی](#fa) · [हिन्दी](#hi)<br>
[বাংলা](#bn) · [اردو](#ur) · [Bahasa Indonesia](#id) · [Bahasa Melayu](#ms) · [Tiếng Việt](#vi) · [ไทย](#th)

<a name="zh-cn"></a>

## 简体中文

刚复制好会议链接，又顺手复制了会议号。以前要切回聊天窗口翻记录，现在按 **`Ctrl + V`**，输入网址中的几个字母，就能把链接找回来。也可以直接按 `↓` 选中上一条，再按回车。

| 用起来怎么样？ | 拾贴怎么做 |
| --- | --- |
| **轻便** | 原生菜单栏应用，不占 Dock，无需账号。搜索、复制和图片文字识别都能离线完成。 |
| **方便** | 面板在鼠标附近弹出，直接打字就能搜索。默认只注册 `Ctrl + V`，可改、可关；不会把 `⌘ + V` 变成历史面板。 |
| **实用** | 收藏常用地址和代码片段，按来源应用、文件名或内容搜索。在面板里按 `⇧ ↩`，图片提取文字，文本去掉格式，文件转为路径。 |
| **本机保存** | 默认保留 200 条，可自定义条数和天数、排除指定应用。可只存内存或加密保存，密钥放在钥匙串。 |

**第一次用：** 打开「拾贴」→ 选择界面语言和保存方式 → 点击「开始记录」→ 正常用 `⌘ + C` 复制几条内容 → 在输入框里按 `Ctrl + V`。授权辅助功能后，选中即可直接粘贴；不授权也能用，选中后再按 `⌘ + V`。

> 如果终端等应用也要用 `Ctrl + V`，在齿轮设置中点击「打开历史」旁的组合键即可更改，或关闭热键，改用菜单栏图标。复制密码、密钥等敏感内容前，请先暂停记录。

新安装默认仅存内存、仅复制。需要钥匙串或辅助功能时，会先解释用途，再由你决定是否授权。图片行可直接点「识别文字」，中英混排可手动选识别语言。关闭面板自动释放缩略图缓存，不删历史。

右击菜单栏图标可「检查更新」。自动检查默认关闭，打开后每天向 GitHub 查询版本，安装前会请你确认。剪贴板内容不会随检查发送。

[安装、快捷键和隐私说明 →](docs/guide.zh-CN.md)

<a name="en"></a>

## English

You copy a meeting link, then copy the meeting ID over it. Instead of reopening the chat, press **`Ctrl + V`**, type part of the URL or press `↓` to select the previous item, then hit Return.

- **Lightweight.** A native menu bar app with no Dock icon or account. Search and image text recognition work offline.
- **Convenient.** The panel opens near your pointer. Start typing to search. `Ctrl + V` is the only default global shortcut; change it or turn it off without remapping `⌘ + V`.
- **Practical.** Pin a snippet or search by content, app or filename. In the panel, `Shift + Return` reads text from an image, strips text formatting or copies file paths.
- **Local.** Keep 200 items by default, change retention limits or exclude apps. Store history in memory or encrypt it with a key in Keychain. Pause before copying secrets.

**Try it:** open **拾贴**, choose your language and storage mode, click **Start recording**, then copy two different items with `⌘ + C`. Open history with `Ctrl + V`. With Accessibility permission, Return pastes directly. Without it, Return copies your selection; press `⌘ + V` to paste.

New installs default to memory-only history and copy-only mode. Clipt explains Keychain and Accessibility before asking. Click **Extract text** next to an image and choose the recognition language. Thumbnails are released on close without deleting history.

Right-click the menu bar icon to check for updates. Daily GitHub checks are opt-in. Installation requires confirmation. Clipboard data is never part of these requests.

[Installation, hotkeys and privacy →](docs/guide.en.md)

<a name="build"></a>

## 构建与验证 · Build and test

在 Mac 上安装含 Swift 6 和 macOS 15 SDK 或更新版本的 Xcode 或 Command Line Tools。在仓库根目录执行：<br>
On a Mac with Xcode or Command Line Tools providing Swift 6 and the macOS 15 SDK or newer, run from the repository root:

```sh
./test.sh
./build.sh
```

输出 / Output: `dist/拾贴.app` · `dist/Clipt-macOS-universal.zip` · `dist/SHA256SUMS`

首次构建从 GitHub 下载并校验 [Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0)，用于签名更新。构建脚本会解压验证两种架构，不安装或运行应用。可用 `./test.sh --vision` 在本机识别合成测试图。<br>
The first build downloads and checksum-verifies Sparkle for signed updates. The script checks both architectures in the extracted ZIP without installing or launching the app. Use `./test.sh --vision` for the local OCR fixture.

[CI builds](https://github.com/henwanla/clipt/actions/workflows/macos.yml) · [Release checklist](docs/releasing.md)

**界面词汇 / UI key:** `开始记录` = Start · `暂停记录` = Pause · `设置` = Settings · `打开历史` = History shortcut · `自动粘贴` = Auto-paste · `退出拾贴` = Quit

<a name="zh-tw"></a>

## 繁體中文

剛才複製的網址被下一段文字蓋掉了？拾貼是輕巧的 Mac 選單列工具。按 **`Ctrl + V`**，輸入幾個字就能找回先前複製的文字、連結、圖片或檔案參照。常用的地址和程式碼還能加入收藏。

首次開啟時按「開始記錄」。允許輔助使用權限後，按 Return 即可直接貼上；否則選取後再按 `⌘ + V`。快捷鍵可自訂或停用，紀錄只留在這台 Mac 上。

<a name="ja"></a>

## 日本語

会議の URL をコピーした後に、会議 ID をコピーしてしまっても、チャットを開き直す必要はありません。Clipt は Mac のメニューバーに常駐する軽量なクリップボード履歴アプリです。**`Ctrl + V`** で履歴を開き、文字を入力して検索できます。よく使う定型文はお気に入りに登録できます。

初回は「記録を開始」をクリックします。アクセシビリティを許可すると、Return で直接ペーストできます。許可しない場合は、項目を選んでから `⌘ + V` でペーストしてください。ショートカットは変更・無効化でき、履歴は Mac 内だけに保存されます。

<a name="ko"></a>

## 한국어

회의 링크를 복사한 뒤 회의 번호까지 복사했다면, 채팅방을 다시 열 필요가 없습니다. Clipt는 Mac 메뉴 막대에서 실행되는 가벼운 클립보드 앱입니다. **`Ctrl + V`** 를 누르고 주소의 일부를 입력해 이전 링크를 찾으세요. 자주 쓰는 문구나 코드도 즐겨찾기에 저장할 수 있습니다.

처음에는 ‘Start recording’를 클릭하세요. 손쉬운 사용 권한을 허용하면 Return 키로 바로 붙여넣을 수 있습니다. 권한 없이도 항목을 선택한 뒤 `⌘ + V` 를 누르면 됩니다. 단축키는 변경하거나 끌 수 있으며 기록은 Mac에만 저장됩니다.

<a name="es"></a>

## Español

¿Copiaste el número de la reunión justo después del enlace? Con Clipt no hace falta volver al chat. Esta aplicación ligera vive en la barra de menús del Mac. Pulsa **`Ctrl + V`** y escribe parte de la dirección para recuperar el enlace. También puedes buscar archivos por nombre, previsualizar imágenes y guardar frases frecuentes en favoritos.

Para empezar, haz clic en «Start recording». Con permiso de Accesibilidad, pulsa Retorno para pegar directamente. Sin ese permiso, selecciona el elemento y pulsa `⌘ + V`. Puedes cambiar o desactivar el atajo. El historial se queda en tu Mac.

<a name="fr"></a>

## Français

Vous avez copié le numéro d’une réunion juste après son lien ? Inutile de rouvrir la conversation. Clipt est un utilitaire léger qui se loge dans la barre des menus du Mac. Appuyez sur **`Ctrl + V`** et saisissez quelques lettres pour retrouver le lien. Vous pouvez aussi prévisualiser une image ou ajouter une réponse type à vos favoris.

Au premier lancement, cliquez sur « Start recording ». Si vous autorisez l’accès aux fonctions d’accessibilité, la touche Retour colle directement l’élément. Sinon, sélectionnez-le puis appuyez sur `⌘ + V`. Le raccourci est modifiable et peut être désactivé. L’historique reste sur votre Mac.

<a name="de"></a>

## Deutsch

Erst den Besprechungslink kopiert, dann die Meeting-ID? Mit Clipt musst du nicht zurück in den Chat. Das schlanke Programm sitzt in der Mac-Menüleiste. Öffne mit **`Ctrl + V`** den Verlauf und tippe einen Teil der Adresse ein. Häufig verwendete Textbausteine kannst du als Favoriten speichern, Bilder direkt ansehen und Dateien nach Namen suchen.

Klicke beim ersten Start auf „Start recording“. Mit der Berechtigung für Bedienungshilfen fügt die Eingabetaste den Eintrag direkt ein. Ohne diese Berechtigung wählst du den Eintrag aus und drückst `⌘ + V`. Das Tastenkürzel lässt sich ändern oder deaktivieren. Der Verlauf bleibt auf deinem Mac.

<a name="pt"></a>

## Português

Copiou o número da reunião logo depois do link? Não precisa voltar à conversa. O Clipt é um aplicativo leve que fica na barra de menus do Mac. Pressione **`Ctrl + V`** e digite parte do endereço para recuperar o link. Você também pode visualizar imagens, buscar arquivos pelo nome e salvar respostas frequentes nos favoritos.

No primeiro uso, clique em “Start recording”. Com a permissão de Acessibilidade, basta pressionar Return para colar. Sem essa permissão, selecione o item e use `⌘ + V`. O atalho pode ser alterado ou desativado. O histórico fica só no seu Mac.

<a name="it"></a>

## Italiano

Hai copiato il codice di una riunione subito dopo il link? Non serve riaprire la chat. Clipt è un’app leggera che trovi nella barra dei menu del Mac. Premi **`Ctrl + V`** e digita una parte dell’indirizzo per recuperare il link. Puoi anche vedere un’anteprima delle immagini e aggiungere ai preferiti le frasi che usi spesso.

Al primo avvio fai clic su «Start recording». Con il permesso di Accessibilità, premi Invio per incollare direttamente. Altrimenti seleziona la voce e premi `⌘ + V`. Puoi cambiare o disattivare la scorciatoia. La cronologia resta sul Mac.

<a name="nl"></a>

## Nederlands

Heb je na de vergaderlink ook het vergadernummer gekopieerd? Je hoeft de chat niet opnieuw te openen. Clipt is een lichte klembordapp in de menubalk van je Mac. Druk op **`Ctrl + V`** en typ een deel van het adres om de link terug te vinden. Veelgebruikte teksten kun je als favoriet bewaren.

Klik de eerste keer op ‘Start recording’. Met toestemming voor Toegankelijkheid plak je direct met Return. Zonder die toestemming kies je een item en druk je op `⌘ + V`. Je kunt de sneltoets aanpassen of uitschakelen. De geschiedenis blijft op je Mac.

<a name="pl"></a>

## Polski

Po skopiowaniu linku do spotkania kopiujesz jego numer. Jak odzyskać link bez wracania do rozmowy? Clipt to lekka aplikacja na pasku menu Maca. Naciśnij **`Ctrl + V`** i wpisz fragment adresu. Możesz też podejrzeć obraz, wyszukać plik po nazwie lub dodać często używany tekst do ulubionych.

Przy pierwszym uruchomieniu kliknij „Start recording”. Po przyznaniu uprawnień w sekcji Dostępność klawisz Return wkleja wybrany element. Bez tych uprawnień wybierz element i naciśnij `⌘ + V`. Skrót można zmienić lub wyłączyć. Historia pozostaje na Macu.

<a name="ru"></a>

## Русский

Скопировали сначала ссылку на встречу, а потом её номер? Возвращаться в чат не нужно. Clipt — лёгкая утилита для строки меню Mac. Нажмите **`Ctrl + V`** и введите часть адреса, чтобы найти ссылку в истории буфера обмена. Часто используемые фразы можно добавить в избранное, а изображения — просмотреть перед вставкой.

При первом запуске нажмите «Start recording». С разрешением в разделе «Универсальный доступ» клавиша Return сразу вставляет выбранное. Без него выберите запись и нажмите `⌘ + V`. Сочетание клавиш можно изменить или отключить. История хранится только на вашем Mac.

<a name="uk"></a>

## Українська

Скопіювали посилання на зустріч, а потім її номер? Повертатися до чату не потрібно. Clipt — легка програма в смузі меню Mac. Натисніть **`Ctrl + V`** і введіть частину адреси, щоб знайти посилання в історії буфера обміну. Часто вживані фрази можна додати до обраного, а зображення — переглянути перед вставленням.

Під час першого запуску натисніть «Start recording». Якщо надати дозвіл у розділі «Доступність», клавіша Return одразу вставить вибраний елемент. Інакше виберіть запис і натисніть `⌘ + V`. Сполучення клавіш можна змінити або вимкнути. Історія залишається на вашому Mac.

<a name="tr"></a>

## Türkçe

Toplantı bağlantısını kopyaladıktan sonra toplantı numarasını da mı kopyaladınız? Sohbete dönmenize gerek yok. Clipt, Mac’in menü çubuğunda çalışan hafif bir pano uygulamasıdır. **`Ctrl + V`** ile geçmişi açıp adresin bir kısmını yazın. Sık kullandığınız metinleri favorilere ekleyebilir ve görselleri yapıştırmadan önce inceleyebilirsiniz.

İlk açılışta “Start recording” düğmesine tıklayın. Erişilebilirlik izni verirseniz Return tuşuyla doğrudan yapıştırabilirsiniz. İzin vermezseniz öğeyi seçip `⌘ + V` tuşlarına basın. Kısayolu değiştirebilir veya kapatabilirsiniz. Geçmiş yalnızca Mac’inizde saklanır.

<a name="ar"></a>

## العربية

نسخت رابط الاجتماع ثم نسخت رقمه؟ لا حاجة للعودة إلى المحادثة. يعمل تطبيق Clipt الخفيف من شريط القوائم على جهاز Mac. اضغط على **`Ctrl + V`** لفتح سجل الحافظة، ثم اكتب جزءًا من العنوان للعثور على الرابط. يمكنك أيضًا معاينة الصور وإضافة العبارات المتكررة إلى المفضلة.

عند التشغيل لأول مرة، انقر على «Start recording». إذا منحت التطبيق إذن تسهيلات الاستخدام، يمكنك اللصق مباشرة بمفتاح Return. وبدون الإذن، اختر العنصر ثم اضغط على `⌘ + V`. يمكنك تغيير الاختصار أو تعطيله، ويبقى السجل على جهازك فقط.

<a name="fa"></a>

## فارسی

بعد از کپی کردن پیوند جلسه، شمارهٔ جلسه را هم کپی کرده‌اید؟ لازم نیست به گفت‌وگو برگردید. Clipt برنامه‌ای سبک در نوار منوی مک است. با **`Ctrl + V`** تاریخچهٔ کلیپ‌بورد را باز کنید و بخشی از نشانی را بنویسید تا پیوند را پیدا کنید. می‌توانید پیش‌نمایش تصاویر را ببینید و متن‌های پرکاربرد را به علاقه‌مندی‌ها اضافه کنید.

بار اول روی «Start recording» کلیک کنید. با مجوز دسترس‌پذیری، کلید Return مورد انتخابی را مستقیماً جای‌گذاری می‌کند. بدون این مجوز، مورد را انتخاب کنید و `⌘ + V` را بزنید. میان‌بر را می‌توانید تغییر دهید یا غیرفعال کنید. تاریخچه فقط روی مک شما می‌ماند.

<a name="hi"></a>

## हिन्दी

मीटिंग का लिंक कॉपी करने के बाद उसका नंबर भी कॉपी कर लिया? अब चैट दोबारा खोलने की ज़रूरत नहीं। Clipt आपके Mac के मेनू बार में चलने वाला हल्का ऐप है। **`Ctrl + V`** दबाकर क्लिपबोर्ड का इतिहास खोलें और लिंक का कुछ हिस्सा टाइप करें। आप तस्वीरें पेस्ट करने से पहले देख सकते हैं और बार-बार इस्तेमाल होने वाले वाक्य पसंदीदा सूची में रख सकते हैं।

पहली बार “Start recording” पर क्लिक करें। एक्सेसिबिलिटी की अनुमति देने पर Return दबाते ही चुनी हुई सामग्री पेस्ट हो जाती है। अनुमति के बिना भी सामग्री चुनकर `⌘ + V` दबा सकते हैं। शॉर्टकट बदल या बंद कर सकते हैं। इतिहास सिर्फ़ आपके Mac पर रहता है।

<a name="bn"></a>

## বাংলা

মিটিংয়ের লিংক কপি করার পর নম্বরটাও কপি করেছেন? লিংক খুঁজতে আর চ্যাটে ফিরতে হবে না। Clipt আপনার Mac-এর মেনু বারে চলা একটি হালকা অ্যাপ। **`Ctrl + V`** চেপে ক্লিপবোর্ডের ইতিহাস খুলুন এবং ঠিকানার কিছু অংশ লিখুন। ছবি পেস্ট করার আগে দেখে নিতে পারেন, আর বারবার ব্যবহার করা লেখা পছন্দের তালিকায় রাখতে পারেন।

প্রথমবার “Start recording” বেছে নিন। অ্যাক্সেসিবিলিটির অনুমতি দিলে Return চাপলেই সরাসরি পেস্ট হবে। অনুমতি না দিলেও পছন্দের আইটেমটি বেছে নিয়ে `⌘ + V` চাপতে পারেন। শর্টকাট বদলানো বা বন্ধ করা যায়। ইতিহাস শুধু আপনার Mac-এ থাকে।

<a name="ur"></a>

## اردو

میٹنگ کا لنک کاپی کرنے کے بعد اس کا نمبر بھی کاپی کر لیا؟ لنک ڈھونڈنے کے لیے دوبارہ چیٹ کھولنے کی ضرورت نہیں۔ Clipt ایک ہلکی پھلکی ایپ ہے جو Mac کے مینیو بار میں چلتی ہے۔ **`Ctrl + V`** دبا کر کلپ بورڈ کی ہسٹری کھولیں اور پتے کا کچھ حصہ لکھیں۔ آپ تصاویر پیسٹ کرنے سے پہلے دیکھ سکتے ہیں اور کثرت سے استعمال ہونے والے جملے پسندیدہ فہرست میں رکھ سکتے ہیں۔

پہلی بار «Start recording» پر کلک کریں۔ اگر آپ ایکسیسبیلٹی کی اجازت دیں تو Return سے براہ راست پیسٹ کر سکتے ہیں۔ ورنہ مطلوبہ چیز منتخب کر کے `⌘ + V` دبائیں۔ شارٹ کٹ تبدیل یا بند کیا جا سکتا ہے۔ ہسٹری صرف آپ کے Mac پر رہتی ہے۔

<a name="id"></a>

## Bahasa Indonesia

Sudah menyalin tautan rapat, lalu menyalin nomor rapat? Anda tidak perlu membuka obrolan lagi. Clipt adalah aplikasi ringan di bar menu Mac. Tekan **`Ctrl + V`** untuk membuka riwayat papan klip, lalu ketik sebagian alamat untuk menemukan tautannya. Anda juga bisa melihat pratinjau gambar dan menyimpan teks yang sering dipakai sebagai favorit.

Saat pertama kali membuka aplikasi, klik “Start recording”. Dengan izin Aksesibilitas, tekan Return untuk langsung menempelkan pilihan. Tanpa izin itu, pilih item lalu tekan `⌘ + V`. Pintasan dapat diubah atau dinonaktifkan. Riwayat hanya tersimpan di Mac Anda.

<a name="ms"></a>

## Bahasa Melayu

Anda menyalin pautan mesyuarat, kemudian menyalin nombor mesyuarat pula? Anda tidak perlu membuka semula perbualan. Clipt ialah aplikasi ringan pada bar menu Mac. Tekan **`Ctrl + V`** untuk membuka sejarah papan klip dan taip sebahagian alamat untuk mencari pautan tadi. Anda juga boleh melihat pratonton imej dan menyimpan teks yang kerap digunakan sebagai kegemaran.

Pada kali pertama, klik “Start recording”. Dengan kebenaran Kebolehcapaian, tekan Return untuk terus menampal pilihan anda. Tanpa kebenaran itu, pilih item dan tekan `⌘ + V`. Pintasan boleh diubah atau dimatikan. Sejarah hanya disimpan pada Mac anda.

<a name="vi"></a>

## Tiếng Việt

Bạn vừa sao chép đường dẫn cuộc họp rồi lại sao chép mã cuộc họp? Không cần mở lại cuộc trò chuyện. Clipt là ứng dụng gọn nhẹ trên thanh menu của Mac. Nhấn **`Ctrl + V`** để mở lịch sử bảng nhớ tạm, rồi nhập một phần địa chỉ để tìm lại đường dẫn. Bạn cũng có thể xem trước hình ảnh và lưu các đoạn văn bản thường dùng vào mục yêu thích.

Lần đầu mở ứng dụng, hãy bấm “Start recording”. Nếu cấp quyền Trợ năng, bạn có thể nhấn Return để dán trực tiếp. Nếu không, hãy chọn mục cần dùng rồi nhấn `⌘ + V`. Bạn có thể đổi hoặc tắt phím tắt. Lịch sử chỉ được lưu trên máy Mac của bạn.

<a name="th"></a>

## ไทย

คัดลอกลิงก์ประชุมแล้วคัดลอกรหัสประชุมทับไปใช่ไหม ไม่ต้องกลับไปค้นในแชตอีกครั้ง Clipt เป็นแอปขนาดเล็กที่อยู่บนแถบเมนูของ Mac กด **`Ctrl + V`** เพื่อเปิดประวัติคลิปบอร์ด แล้วพิมพ์บางส่วนของที่อยู่เพื่อค้นหาลิงก์เดิม คุณยังดูตัวอย่างรูปภาพและเพิ่มข้อความที่ใช้บ่อยไว้ในรายการโปรดได้ด้วย

เมื่อเปิดแอปครั้งแรก ให้คลิก “Start recording” หากอนุญาตการช่วยการเข้าถึงแล้ว ให้กด Return เพื่อวางได้ทันที หากไม่อนุญาต ให้เลือกรายการแล้วกด `⌘ + V` คุณเปลี่ยนหรือปิดปุ่มลัดได้ ประวัติจะถูกเก็บไว้ใน Mac ของคุณเท่านั้น

[↑ 阅读语言 · Languages](#languages)
