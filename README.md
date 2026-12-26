# TFT Local Coach

Bản thử nghiệm đọc ảnh chụp màn hình trên iPhone bằng Apple Vision. App đối chiếu tên tướng trong shop với danh sách bạn nhập và dùng vàng, cấp, XP để gợi ý theo kế hoạch đã chọn. Ảnh và kết quả được xử lý trên máy. Thử bằng một ảnh đã lưu hoặc gọi nhanh qua Phím tắt.

## Cài bản thử

### Với Windows và GitHub Actions

1. Tạo một repo GitHub Private trống cho **TFT Local Coach**. Mở PowerShell ngay trong thư mục `TFTLocalCoach` chứa file README này, điền URL của repo mới, rồi chạy:

   ```powershell
   git init -b main
   git add -- .github TFTLocalCoach TFTLocalCoach.xcodeproj README.md
   git commit -m "Prepare TFT Local Coach iPhone build"
   git remote add origin https://github.com/TAI-KHOAN/TFTLocalCoach.git
   git push -u origin main
   ```

   Thư mục gốc trên GitHub cần có `TFTLocalCoach.xcodeproj` và `.github/workflows/build-ipa.yml`. File IPA và ZIP của game nằm ngoài project này.
2. Mở **Actions → Build TFT Local Coach IPA → Run workflow** trên nhánh mặc định. GitHub dùng máy macOS để build. Khi run thành công, tải `TFTLocalCoach-unsigned.ipa` ở phần **Artifacts**. [Hướng dẫn chạy workflow](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/manually-run-a-workflow)
3. Trên Windows, mở **Sideloadly**, cắm iPhone bằng USB và xác nhận tin cậy máy tính. Chọn file `TFTLocalCoach-unsigned.ipa` và dùng chế độ ký bằng tài khoản Apple bình thường. Làm theo yêu cầu xác thực trên thiết bị. [Hướng dẫn Sideloadly](https://sideloadly.io/)
4. Nếu iPhone yêu cầu, bật **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển** rồi làm theo lời nhắc khởi động lại. Với tài khoản Apple miễn phí, bản ký thường cần làm mới sau 7 ngày. [Chế độ nhà phát triển của Apple](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) · [Hạn bản ký trong Sideloadly](https://sideloadly.io/faq#how-long-will-i-be-able-to-use-the-sideloaded-app)

### Với Xcode trên Mac

1. Trên Mac, mở `TFTLocalCoach.xcodeproj` bằng Xcode.
2. Chọn target **TFTLocalCoach**, mở **Signing & Capabilities** rồi chọn Team của bạn. Đổi Bundle Identifier sang ID riêng nếu Xcode báo trùng.
3. Chọn iPhone chạy iOS 17 trở lên, bấm **Run** và mở app một lần.

## Hiệu chỉnh bằng ảnh thật

1. Nhập tên các tướng theo thứ tự ưu tiên, đúng tên hiển thị trong game. Đặt cấp dự định roll và số vàng muốn giữ.
2. Chụp ảnh ngang trong TFT lúc shop đang mở. Trong app, bấm **Chọn ảnh đã mở shop**.
3. Chọn lần lượt từng vùng rồi kéo một hình chữ nhật quanh nội dung. **Vàng** khoanh riêng con số. **Cấp** khoanh số cấp hoặc nhãn cấp. **XP** khoanh cặp số dạng `8/20` nếu thấy. **Tên tướng trong shop** khoanh hàng tên trên các thẻ.
4. Bấm **Phân tích ảnh này** và kiểm tra vàng, cấp trong kết quả. Nếu thấy `?`, khoanh lại. Có thể xoay iPhone ngang để vùng đánh dấu rộng hơn.

Ví dụ, với 42 vàng, cấp 5 và `8/20` XP, kế hoạch roll ở cấp 6 và chừa 30 vàng cho phép mua 12 vàng XP để lên cấp 6. Nếu tướng mục tiêu xuất hiện trong shop, app ưu tiên báo tên tướng đó và nhắc kiểm tra giá.

## Cập nhật trực tiếp trên iOS 27 trở lên

1. Hiệu chỉnh ảnh và nhập tướng ưu tiên theo hướng dẫn ở trên. Xoay iPhone ngang như khi chụp ảnh hiệu chỉnh.
2. Chọn **Bật cập nhật trực tiếp**, xác nhận chia sẻ màn hình của iOS, rồi chuyển sang TFT và mở cửa hàng.
3. App đọc tối đa khoảng một khung hình mỗi giây. Khi gợi ý ổn định qua hai lần đọc, app có thể báo bằng giọng nói và cập nhật thẻ **Live Activity**. Nhấn giữ thẻ trên **Dynamic Island** khi iOS hiển thị nó để xem gợi ý và giải thích. Bạn cũng có thể xem thẻ trên màn hình khóa. Trên Windows khi ký lại IPA, giữ phần mở rộng `CoachMenuWidget` để iOS hiển thị thẻ.
4. Nếu muốn gọi menu tạm thời trong game, tạo Phím tắt gồm **Xem menu TFT trực tiếp → Hiển thị kết quả**, rồi gán vào nút Tác vụ hoặc Chạm mặt sau. Thao tác này đọc kết quả mới nhất của thẻ đang chạy, vì vậy cần cho phép Live Activities trên iPhone.
5. Để dừng, dùng nút chia sẻ màn hình của iOS hoặc quay lại app và bấm **Dừng cập nhật**.

Menu trong app luôn hiển thị gợi ý hiện tại. Vị trí và thời điểm thẻ nổi xuất hiện do iOS quyết định. [Live Activities trên iPhone](https://support.apple.com/guide/iphone/view-live-activities-in-the-dynamic-island-iph28f50d10d/ios)

Chế độ này phân tích trên iPhone, không lưu hay gửi khung hình. Hãy thử với chế độ luyện tập. Riot không cho phép công cụ bên ngoài đưa ra chỉ dẫn theo trạng thái trận PvP đang diễn ra. [Chính sách TFT của Riot](https://developer.riotgames.com/docs/tft#general-teamfight-tactics-policy)

## Giải thích gợi ý bằng AI

Mở **Menu AI → Chạy AI với tình huống mẫu** để kiểm tra model ngay sau khi cài. Bật **AI trên iPhone → Giải thích gợi ý bằng AI** trước khi bắt đầu phiên trực tiếp. Trên thiết bị hỗ trợ Apple Intelligence, Apple Foundation Models nhận phần văn bản mà Vision đã đọc và giải thích gợi ý bằng tiếng Việt. Tính năng này cũng hoạt động với ảnh đã lưu trên iOS 26 trở lên nếu model trên máy hỗ trợ tiếng Việt. [Apple Foundation Models](https://developer.apple.com/documentation/foundationmodels/systemlanguagemodel)

Coach tính ngay các phương án mua, roll hoặc lên cấp bằng vàng, XP và danh sách tướng bạn chọn. Model bổ sung lời giải thích khi có kết quả, còn gợi ý cơ bản vẫn hiện nếu model bận hoặc chưa sẵn sàng.

## Gọi nhanh bằng Phím tắt

1. Tạo phím tắt mới trong **Phím tắt**. Thêm **Chụp ảnh màn hình** (*Take Screenshot*).
2. Thêm tác vụ **Phân tích ảnh TFT** của **TFT Local Coach**. Chọn ảnh từ bước đầu làm đầu vào. Nếu Phím tắt không nối được kiểu ảnh, thêm **Chuyển đổi hình ảnh** (*Convert Image*) sang PNG ở giữa.
3. Thêm **Hiển thị kết quả** (*Show Result*) hoặc **Đọc văn bản** (*Speak Text*) và chọn kết quả của bước phân tích.
4. Gán phím tắt ở **Cài đặt → Trợ năng → Cảm ứng → Chạm mặt sau**, hoặc **Cài đặt → Nút Tác vụ** nếu thiết bị có nút này. Thử trước với ảnh luyện tập.

Phím tắt xử lý một ảnh mỗi lần gọi. Tên và trang bị trên bàn, máu, đối thủ và tướng trên hàng chờ chưa được nhận diện. Các gợi ý vàng dùng mức mặc định của TFT thường là 4 vàng cho 4 XP và 2 vàng mỗi lượt roll, nên cần kiểm tra nếu lõi hoặc chế độ thay đổi chi phí. Trên iPhone, cách hệ thống hiện kết quả phụ thuộc cách gọi phím tắt. Riot không cho phép dùng gợi ý trực tiếp theo trạng thái trận đấu trong trận PvP. Bản thử phù hợp để đánh giá bằng ảnh đã lưu. [Chính sách TFT của Riot](https://developer.riotgames.com/docs/tft#general-teamfight-tactics-policy)
