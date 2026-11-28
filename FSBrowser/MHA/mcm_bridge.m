#import "mcm_bridge.h"
#import <dlfcn.h>
#import <fcntl.h>
#import <stdlib.h>
#import <unistd.h>
#import <xpc/xpc.h>

typedef void *(*MCMQueryCreate)(void);
typedef void (*MCMQuerySetU64)(void *, uint64_t);
typedef void (*MCMQuerySetXPC)(void *, xpc_object_t);
typedef void *(*MCMQueryGetPointer)(void *);
typedef bool (*MCMQueryIterate)(void *, bool (^)(void *));
typedef char *(*MCMCopyToken)(void *);
typedef const char *(*MCMGetPath)(void *);
typedef const char *(*MCMGetIdentifier)(void *);
typedef void *(*MCMObjectCopy)(void *);
typedef bool (*MCMObjectActivate)(void *, bool);
typedef void (*MCMObjectFree)(void *);
typedef int (*MCMErrorGetInt)(void *);
typedef const char *(*MCMErrorGetString)(void *);
typedef void (*MCMQueryFree)(void *);

typedef struct {
    void *handle;
    MCMQueryCreate queryCreate;
    MCMQuerySetU64 querySetClass;
    MCMQuerySetXPC querySetIdentifiers;
    MCMQuerySetXPC querySetGroupIdentifiers;
    MCMQuerySetU64 querySetFlags;
    MCMQuerySetU64 querySetPart;
    MCMQueryGetPointer queryGetSingle;
    MCMQueryGetPointer queryGetLastError;
    MCMQueryIterate queryIterate;
    MCMQueryFree queryFree;
    MCMGetPath objectGetPath;
    MCMGetIdentifier objectGetIdentifier;
    MCMObjectCopy objectCopy;
    MCMCopyToken objectCopyToken;
    MCMObjectActivate objectActivate;
    MCMObjectFree objectFree;
    MCMErrorGetInt errorGetPOSIX;
    MCMErrorGetString errorGetMessage;
} MCMAPI;

static MCMAPI *MCMSharedAPI(void) {
    static MCMAPI api;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        api.handle = dlopen(
            "/usr/lib/system/libsystem_containermanager.dylib",
            RTLD_NOW | RTLD_LOCAL
        );
        void *handle = api.handle ?: RTLD_DEFAULT;
#define LOAD(field, symbol) api.field = (__typeof(api.field))dlsym(handle, symbol)
        LOAD(queryCreate, "container_query_create");
        LOAD(querySetClass, "container_query_set_class");
        LOAD(querySetIdentifiers, "container_query_set_identifiers");
        LOAD(querySetGroupIdentifiers, "container_query_set_group_identifiers");
        LOAD(querySetFlags, "container_query_operation_set_flags");
        LOAD(querySetPart, "container_query_operation_set_part");
        LOAD(queryGetSingle, "container_query_get_single_result");
        LOAD(queryGetLastError, "container_query_get_last_error");
        LOAD(queryIterate, "container_query_iterate_results_sync");
        LOAD(queryFree, "container_query_free");
        LOAD(objectGetPath, "container_object_get_path");
        LOAD(objectGetIdentifier, "container_object_get_identifier");
        LOAD(objectCopy, "container_object_copy");
        LOAD(objectCopyToken, "container_copy_sandbox_token");
        LOAD(objectActivate, "container_object_sandbox_extension_activate");
        LOAD(objectFree, "container_object_free");
        LOAD(errorGetPOSIX, "container_error_get_posix_errno");
        LOAD(errorGetMessage, "container_error_get_message");
#undef LOAD
    });
    return &api;
}

BOOL MCMBridgeAvailable(void) {
    MCMAPI *api = MCMSharedAPI();
    return api->queryCreate && api->querySetClass &&
        api->querySetIdentifiers && api->querySetGroupIdentifiers &&
        api->querySetFlags && api->queryGetSingle && api->queryFree &&
        api->objectGetPath && api->objectCopy && api->objectCopyToken &&
        api->objectActivate && api->objectFree;
}

NSArray<NSString *> *MCMEnumerateIdentifiersForClass(uint64_t cls, NSUInteger limit, NSString **error) {
    MCMAPI *api = MCMSharedAPI();
    if (!api->queryCreate || !api->querySetClass || !api->querySetFlags ||
        !api->queryIterate || !api->objectGetIdentifier || !api->queryFree ||
        limit == 0) {
        if (error) *error = @"missing symbols";
        return @[];
    }

    void *query = api->queryCreate();
    if (!query) { if (error) *error = @"query create failed"; return @[]; }

    api->querySetClass(query, cls);
    api->querySetFlags(query, 0x100000000ULL);
    if (api->querySetPart) api->querySetPart(query, 0);

    NSMutableOrderedSet<NSString *> *set = [NSMutableOrderedSet orderedSet];
    BOOL iterated = api->queryIterate(query, ^bool(void *object) {
        const char *raw = object ? api->objectGetIdentifier(object) : NULL;
        NSString *identifier = raw ? [NSString stringWithUTF8String:raw] : nil;
        if (identifier.length) [set addObject:identifier];
        return set.count < limit;
    });
    if (!iterated && set.count < limit && error) {
        void *queryError = api->queryGetLastError ? api->queryGetLastError(query) : NULL;
        int posix = queryError && api->errorGetPOSIX ? api->errorGetPOSIX(queryError) : 0;
        const char *message = queryError && api->errorGetMessage
            ? api->errorGetMessage(queryError) : NULL;
        *error = [NSString stringWithFormat:@"enumeration denied posix=%d message=%s",
            posix, message ?: "unknown"];
    }

    api->queryFree(query);
    return set.array;
}

NSString *MCMContainerPathForIdentifier(uint64_t cls, NSString *identifier, BOOL group, NSString **error) {
    MCMAPI *api = MCMSharedAPI();
    MCMQuerySetXPC setIdentifiers = group
        ? api->querySetGroupIdentifiers
        : api->querySetIdentifiers;
    if (!api->queryCreate || identifier.length == 0) {
        if (error) *error = @"lib not loaded or identifier empty";
        return nil;
    }
    if (!api->querySetClass || !setIdentifiers || !api->querySetFlags ||
        !api->queryGetSingle || !api->objectGetPath || !api->queryFree) {
        if (error) *error = @"missing path lookup symbols";
        return nil;
    }

    void *query = api->queryCreate();
    if (!query) { if (error) *error = @"query create failed"; return nil; }

    api->querySetClass(query, cls);
    xpc_object_t value = xpc_string_create(identifier.UTF8String);
    setIdentifiers(query, value);
#if !OS_OBJECT_USE_OBJC
    xpc_release(value);
#endif
    api->querySetFlags(query, 0x100000000ULL);
    if (api->querySetPart) api->querySetPart(query, 0);

    void *result = api->queryGetSingle(query);
    if (!result) {
        if (error) {
            void *queryError = api->queryGetLastError ? api->queryGetLastError(query) : NULL;
            int posix = queryError && api->errorGetPOSIX ? api->errorGetPOSIX(queryError) : 0;
            const char *message = queryError && api->errorGetMessage
                ? api->errorGetMessage(queryError) : NULL;
            *error = [NSString stringWithFormat:@"lookup denied posix=%d message=%s",
                posix, message ?: "unknown"];
        }
        api->queryFree(query);
        return nil;
    }

    const char *rawPath = api->objectGetPath(result);
    NSString *path = rawPath ? [NSString stringWithUTF8String:rawPath] : nil;
    if ([path isEqualToString:@"/var"] || [path hasPrefix:@"/var/"])
        path = [@"/private" stringByAppendingString:path];
    api->queryFree(query);
    return path.length ? path : nil;
}

static BOOL MCMSafeIdentifier(NSString *identifier) {
    if (identifier.length == 0 || identifier.length > 255) return NO;
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:
        @"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_"];
    return [identifier rangeOfCharacterFromSet:allowed.invertedSet].location == NSNotFound;
}

@interface MCMLease : NSObject
@property (nonatomic, copy) NSString *rootPath;
@property (nonatomic, assign) int64_t handle;
@end

@implementation MCMLease
@end

static NSMutableDictionary<NSString *, MCMLease *> *leases;

static NSString *MCMLeaseKey(uint64_t cls, NSString *identifier, BOOL group) {
    return [NSString stringWithFormat:@"%llu-%@-%d", cls, identifier, group];
}

NSString *MCMActivateContainerPath(uint64_t cls, NSString *identifier, BOOL group, NSString **error) {
    if (!MCMSafeIdentifier(identifier)) {
        if (error) *error = @"unsafe identifier";
        return nil;
    }
    static dispatch_once_t once;
    dispatch_once(&once, ^{ leases = [NSMutableDictionary dictionary]; });

    NSString *key = MCMLeaseKey(cls, identifier, group);
    MCMLease *existing = leases[key];
    if (existing) return existing.rootPath;

    MCMAPI *api = MCMSharedAPI();
    if (!api->objectCopy || !api->objectCopyToken || !api->objectActivate || !api->objectFree) {
        if (error) *error = @"missing activate symbols";
        return nil;
    }

    void *query = api->queryCreate();
    if (!query) { if (error) *error = @"query create failed"; return nil; }

    api->querySetClass(query, cls);
    MCMQuerySetXPC setIds = group ? api->querySetGroupIdentifiers : api->querySetIdentifiers;
    xpc_object_t value = xpc_string_create(identifier.UTF8String);
    setIds(query, value);
#if !OS_OBJECT_USE_OBJC
    xpc_release(value);
#endif
    api->querySetFlags(query, 0x100000000ULL);
    if (api->querySetPart) api->querySetPart(query, 0);

    void *result = api->queryGetSingle(query);
    if (!result) {
        if (error) *error = @"activate lookup failed";
        api->queryFree(query);
        return nil;
    }

    void *copied = api->objectCopy(result);
    api->queryFree(query);
    if (!copied) { if (error) *error = @"object copy failed"; return nil; }

    char *token = api->objectCopyToken(copied);
    if (!token) {
        api->objectFree(copied);
        if (error) *error = @"no token";
        return nil;
    }

    BOOL activated = api->objectActivate(copied, true);
    free(token);
    if (!activated) {
        api->objectFree(copied);
        if (error) *error = @"activate failed";
        return nil;
    }

    const char *rawPath = api->objectGetPath(copied);
    NSString *path = rawPath ? [NSString stringWithUTF8String:rawPath] : nil;
    if ([path isEqualToString:@"/var"] || [path hasPrefix:@"/var/"])
        path = [@"/private" stringByAppendingString:path];
    api->objectFree(copied);

    if (!path.length) { if (error) *error = @"empty path after activate"; return nil; }

    MCMLease *lease = [MCMLease new];
    lease.rootPath = path;
    lease.handle = 1;

    int descriptor = open(
        lease.rootPath.fileSystemRepresentation,
        O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
    );
    if (descriptor < 0) {
        if (error) {
            *error = [NSString stringWithFormat:@"container root open failed errno=%d", errno];
        }
        return nil;
    }
    close(descriptor);
    leases[key] = lease;
    return lease.rootPath;
}

int64_t MCMActivateContainer(uint64_t cls, NSString *identifier, BOOL group, NSString **error) {
    return MCMActivateContainerPath(cls, identifier, group, error) ? 1 : -1;
}
