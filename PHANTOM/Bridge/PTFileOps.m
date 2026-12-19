//
//  PTFileOps.m
//

#import "PTFileOps.h"
#import <fcntl.h>
#import <unistd.h>
#import <errno.h>
#import <string.h>
#import <sys/stat.h>

NSString *PTErrnoString(int code) {
    return [NSString stringWithFormat:@"%s (%d)", strerror(code), code];
}

static NSError *PTMakeError(int code, NSString *what) {
    NSString *msg = [NSString stringWithFormat:@"%@ — %@", what, PTErrnoString(code)];
    return [NSError errorWithDomain:@"com.phantom.fileops"
                               code:code
                           userInfo:@{NSLocalizedDescriptionKey: msg}];
}

BOOL PTWriteInPlace(NSString *path, NSData *data, NSError **error) {
    if (!path.length || data.length == 0) {
        if (error) *error = PTMakeError(EINVAL, @"tham số rỗng");
        return NO;
    }
    const char *p = path.fileSystemRepresentation;
    int fd = open(p, O_RDWR | O_CLOEXEC);
    if (fd < 0) {
        if (error) *error = PTMakeError(errno, @"không mở được để ghi");
        return NO;
    }
    struct stat st;
    if (fstat(fd, &st) != 0) {
        int e = errno;
        close(fd);
        if (error) *error = PTMakeError(e, @"không đọc được kích thước");
        return NO;
    }
    if ((unsigned long long)st.st_size != (unsigned long long)data.length) {
        int e = EINVAL;
        close(fd);
        if (error) {
            *error = [NSError errorWithDomain:@"com.phantom.fileops"
                                         code:e
                                     userInfo:@{NSLocalizedDescriptionKey:
                                                    [NSString stringWithFormat:
                                                     @"kích thước lệch: file hiện tại %lld B, patch %lu B",
                                                     (long long)st.st_size, (unsigned long)data.length]}];
        }
        return NO;
    }

    const uint8_t *bytes = (const uint8_t *)data.bytes;
    size_t total = (size_t)data.length;
    size_t written = 0;
    while (written < total) {
        ssize_t n = pwrite(fd, bytes + written, total - written, (off_t)written);
        if (n <= 0) {
            int e = errno;
            close(fd);
            if (error) *error = PTMakeError(e, @"ghi thất bại");
            return NO;
        }
        written += (size_t)n;
    }
    if (fsync(fd) != 0) {
        int e = errno;
        close(fd);
        if (error) *error = PTMakeError(e, @"fsync thất bại");
        return NO;
    }
    close(fd);
    return YES;
}

NSData *PTReadChunk(NSString *path, unsigned long long offset, NSUInteger maxBytes, NSError **error) {
    const char *p = path.fileSystemRepresentation;
    int fd = open(p, O_RDONLY | O_CLOEXEC);
    if (fd < 0) {
        if (error) *error = PTMakeError(errno, @"không mở được để đọc");
        return nil;
    }
    if (offset && lseek(fd, (off_t)offset, SEEK_SET) < 0) {
        int e = errno;
        close(fd);
        if (error) *error = PTMakeError(e, @"seek thất bại");
        return nil;
    }
    NSMutableData *buf = [NSMutableData dataWithLength:maxBytes];
    ssize_t got = read(fd, buf.mutableBytes, maxBytes);
    close(fd);
    if (got < 0) {
        if (error) *error = PTMakeError(errno, @"đọc thất bại");
        return nil;
    }
    [buf setLength:(NSUInteger)got];
    return buf;
}
