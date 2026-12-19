//
//  PTStdoutCapture.h
//  Hứng stdout của vendor (printf) để đưa vào tab Nhật ký / Chẩn đoán.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

void PTCaptureBegin(void);
/// Lấy toàn bộ dữ liệu đã hứng được kể từ lần drain trước.
NSString *PTCaptureDrain(void);
void PTCaptureEnd(void);
BOOL PTCaptureActive(void);

NS_ASSUME_NONNULL_END
