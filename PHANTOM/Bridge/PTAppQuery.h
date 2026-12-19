//
//  PTAppQuery.h
//  Truy vấn thông tin app đã cài bằng LSApplicationWorkspace (không cần entitlement).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Trả về: installed, bundleIdentifier, name, version, build, bundlePath,
/// dataContainer, executable  (khoá nào không lấy được thì vắng mặt).
NSDictionary<NSString *, id> *PTQueryApp(NSString *bundleID);

/// Danh sách bundle id của toàn bộ app người dùng đã cài (có thể rỗng nếu bị chặn).
NSArray<NSString *> *PTListUserApps(void);

/// Tên máy + phiên bản iOS + build (vd: iPhone17,1 / 27.0 / 24A5390f).
NSDictionary<NSString *, NSString *> *PTDeviceFacts(void);

NS_ASSUME_NONNULL_END
