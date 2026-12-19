//
//  PTFileOps.h
//  Ghi tại chỗ (giữ nguyên inode + kích thước) — đúng yêu cầu của bundle UnityFS.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Ghi đè nội dung file tại chỗ. Không tạo file mới, không đổi inode.
/// `data.length` phải bằng kích thước file hiện tại (kiểm tra bên trong).
BOOL PTWriteInPlace(NSString *path, NSData *data, NSError **error);

/// Đọc tối đa `maxBytes` từ offset (dùng cho file lớn).
NSData *_Nullable PTReadChunk(NSString *path, unsigned long long offset, NSUInteger maxBytes, NSError **error);

/// Nhãn POSIX của lỗi (vd "EACCES (13)").
NSString *PTErrnoString(int code);

NS_ASSUME_NONNULL_END
