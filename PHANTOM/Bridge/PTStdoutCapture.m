//
//  PTStdoutCapture.m
//

#import "PTStdoutCapture.h"
#import <unistd.h>
#import <pthread.h>

static int gSavedFD = -1;
static int gReadFD = -1;
static int gWriteFD = -1;
static NSMutableData *gBuffer = nil;
static NSLock *gBufferLock = nil;
static dispatch_source_t gSource = nil;
static pthread_mutex_t gMutex = PTHREAD_MUTEX_INITIALIZER;

void PTCaptureBegin(void) {
    pthread_mutex_lock(&gMutex);
    if (gSavedFD != -1) {
        pthread_mutex_unlock(&gMutex);
        return;
    }
    int fds[2] = {-1, -1};
    if (pipe(fds) != 0) {
        pthread_mutex_unlock(&gMutex);
        return;
    }
    gReadFD = fds[0];
    gWriteFD = fds[1];
    gBuffer = [NSMutableData data];
    gBufferLock = [NSLock new];

    fflush(stdout);
    fflush(stderr);
    gSavedFD = dup(STDOUT_FILENO);
    dup2(gWriteFD, STDOUT_FILENO);
    setvbuf(stdout, NULL, _IONBF, 0);

    dispatch_queue_t q = dispatch_queue_create("phantom.stdout", DISPATCH_QUEUE_SERIAL);
    gSource = dispatch_source_create(DISPATCH_SOURCE_TYPE_READ, (uintptr_t)gReadFD, 0, q);
    if (gSource) {
        dispatch_source_set_event_handler(gSource, ^{
            uint8_t chunk[8192];
            ssize_t n = read(gReadFD, chunk, sizeof(chunk));
            if (n > 0) {
                [gBufferLock lock];
                [gBuffer appendBytes:chunk length:(NSUInteger)n];
                [gBufferLock unlock];
            }
        });
        dispatch_resume(gSource);
    }
    pthread_mutex_unlock(&gMutex);
}

NSString *PTCaptureDrain(void) {
    if (!gBufferLock) return @"";
    [gBufferLock lock];
    NSString *s = [[NSString alloc] initWithData:gBuffer encoding:NSUTF8StringEncoding];
    if (!s) {
        s = [[NSString alloc] initWithData:gBuffer encoding:NSISOLatin1StringEncoding] ?: @"";
    }
    [gBuffer setLength:0];
    [gBufferLock unlock];
    return s ?: @"";
}

void PTCaptureEnd(void) {
    pthread_mutex_lock(&gMutex);
    if (gSavedFD == -1) {
        pthread_mutex_unlock(&gMutex);
        return;
    }
    fflush(stdout);
    dup2(gSavedFD, STDOUT_FILENO);
    close(gSavedFD);
    gSavedFD = -1;
    if (gSource) {
        dispatch_source_cancel(gSource);
        gSource = nil;
    }
    if (gWriteFD >= 0) { close(gWriteFD); gWriteFD = -1; }
    if (gReadFD >= 0) { close(gReadFD); gReadFD = -1; }
    pthread_mutex_unlock(&gMutex);
}

BOOL PTCaptureActive(void) {
    return gSavedFD != -1;
}
