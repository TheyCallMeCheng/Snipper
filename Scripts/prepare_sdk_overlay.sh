#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SDK_PATH="$(xcrun --show-sdk-path)"
REAL_SDK_PATH="$(cd "$SDK_PATH" && pwd -P)"

STUB_ROOT="$ROOT_DIR/build/sdk_stubs"
OVERLAY_YAML="$ROOT_DIR/build/sdk_vfs_overlay.yaml"

MISSING_LIST=()

check_header() {
    local fw="$1"
    local hdr="$2"
    if [[ ! -f "$SDK_PATH/System/Library/Frameworks/${fw}.framework/Headers/${hdr}" ]]; then
        MISSING_LIST+=("${fw}/${hdr}")
    fi
}

check_header "CoreData" "NSManagedObjectModel.h"
check_header "CoreData" "NSEntityMigrationPolicy.h"
check_header "CoreData" "NSManagedObjectModelReference.h"
check_header "CoreImage" "CIRenderDestination.h"
check_header "Metal" "MTLCaptureManager.h"
check_header "Metal" "MTLCaptureScope.h"
check_header "Metal" "MTLCommandQueue.h"
check_header "Metal" "MTLLibrary.h"

if [[ ${#MISSING_LIST[@]} -eq 0 ]]; then
    exit 0
fi

mkdir -p "$STUB_ROOT/CoreData" "$STUB_ROOT/CoreImage" "$STUB_ROOT/Metal"

cat > "$STUB_ROOT/CoreData/NSManagedObjectModel.h" <<'H'
#import <Foundation/Foundation.h>
@interface NSManagedObjectModel : NSObject <NSSecureCoding, NSCopying>
@end
H

cat > "$STUB_ROOT/CoreData/NSEntityMigrationPolicy.h" <<'H'
#import <Foundation/Foundation.h>
@interface NSEntityMigrationPolicy : NSObject
@end
H

cat > "$STUB_ROOT/CoreData/NSManagedObjectModelReference.h" <<'H'
#import <Foundation/Foundation.h>
@interface NSManagedObjectModelReference : NSObject
@end
H

cat > "$STUB_ROOT/CoreImage/CIRenderDestination.h" <<'H'
#import <Foundation/Foundation.h>
@interface CIRenderDestination : NSObject
@end
@interface CIRenderTask : NSObject
@end
@interface CIRenderInfo : NSObject
@end
H

cat > "$STUB_ROOT/Metal/MTLCaptureManager.h" <<'H'
#import <Foundation/Foundation.h>
@interface MTLCaptureDescriptor : NSObject <NSCopying>
@end
@interface MTLCaptureManager : NSObject
@end
H

cat > "$STUB_ROOT/Metal/MTLCaptureScope.h" <<'H'
#import <Foundation/Foundation.h>
@protocol MTLCaptureScope <NSObject>
@end
H

cat > "$STUB_ROOT/Metal/MTLCommandQueue.h" <<'H'
#import <Foundation/Foundation.h>
#import <Metal/MTLDefines.h>
@protocol MTLDevice;
@protocol MTLCommandBuffer;
@class MTLCommandBufferDescriptor;
@class MTLCommandQueueDescriptor;
@protocol MTLCommandQueue <NSObject>
@property (nullable, copy, atomic) NSString *label;
@property (readonly) id <MTLDevice> device;
- (nullable id <MTLCommandBuffer>)commandBuffer;
- (nullable id <MTLCommandBuffer>)commandBufferWithDescriptor:(MTLCommandBufferDescriptor *)descriptor;
- (nullable id <MTLCommandBuffer>)commandBufferWithUnretainedReferences;
@end
@interface MTLCommandQueueDescriptor : NSObject <NSCopying>
@property (readwrite, nonatomic) NSUInteger maxCommandBufferCount;
@end
H

FALLBACK_MTLLIB="/Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk/System/Library/Frameworks/Metal.framework/Headers/MTLLibrary.h"
if [[ -f "$FALLBACK_MTLLIB" ]]; then
    cp "$FALLBACK_MTLLIB" "$STUB_ROOT/Metal/MTLLibrary.h"
else
    cat > "$STUB_ROOT/Metal/MTLLibrary.h" <<'H'
#import <Foundation/Foundation.h>
#import <Metal/MTLDefines.h>
@protocol MTLDevice;
@protocol MTLFunction <NSObject>
@end
@interface MTLCompileOptions : NSObject <NSCopying>
@end
@protocol MTLLibrary <NSObject>
@property (nullable, copy, atomic) NSString *label;
@property (readonly) id <MTLDevice> device;
@end
H
fi

cat >> "$STUB_ROOT/Metal/MTLLibrary.h" <<'H'

#ifndef SNIPPER_MTL_COMPLETION_TYPEDEFS
#define SNIPPER_MTL_COMPLETION_TYPEDEFS
@class MTLRenderPipelineReflection;
@class MTLComputePipelineReflection;
@protocol MTLRenderPipelineState;
@protocol MTLComputePipelineState;
@protocol MTLDynamicLibrary;
typedef __autoreleasing MTLRenderPipelineReflection * __nullable MTLAutoreleasedRenderPipelineReflection;
typedef __autoreleasing MTLComputePipelineReflection * __nullable MTLAutoreleasedComputePipelineReflection;
typedef void (^MTLNewLibraryCompletionHandler)(id <MTLLibrary> __nullable library, NSError * __nullable error);
typedef void (^MTLNewDynamicLibraryCompletionHandler)(id <MTLDynamicLibrary> __nullable dynamicLibrary, NSError * __nullable error);
typedef void (^MTLNewRenderPipelineStateCompletionHandler)(id <MTLRenderPipelineState> __nullable renderPipelineState, NSError * __nullable error);
typedef void (^MTLNewRenderPipelineStateWithReflectionCompletionHandler)(id <MTLRenderPipelineState> __nullable renderPipelineState, MTLRenderPipelineReflection * _Nullable_result reflection, NSError * __nullable error);
typedef void (^MTLNewComputePipelineStateCompletionHandler)(id <MTLComputePipelineState> __nullable computePipelineState, NSError * __nullable error);
typedef void (^MTLNewComputePipelineStateWithReflectionCompletionHandler)(id <MTLComputePipelineState> __nullable computePipelineState, MTLComputePipelineReflection * _Nullable_result reflection, NSError * __nullable error);
#endif
H

python3 - "$SDK_PATH" "$REAL_SDK_PATH" "$STUB_ROOT" "$OVERLAY_YAML" "${MISSING_LIST[@]}" <<'PY'
import json, os, sys

sdk_path, real_sdk_path, stub_root, overlay_yaml = sys.argv[1:5]
missing = sys.argv[5:]

by_fw = {}
for item in missing:
    fw, hdr = item.split("/", 1)
    by_fw.setdefault(fw, []).append(hdr)

roots = []
sdk_roots = [sdk_path] if sdk_path == real_sdk_path else [sdk_path, real_sdk_path]

for base_sdk in sdk_roots:
    for fw, hdrs in sorted(by_fw.items()):
        contents = [
            {
                "name": hdr,
                "type": "file",
                "external-contents": os.path.join(stub_root, fw, hdr),
            }
            for hdr in sorted(hdrs)
        ]
        roots.append({
            "name": os.path.join(base_sdk, "System/Library/Frameworks", f"{fw}.framework", "Headers"),
            "type": "directory",
            "contents": contents,
        })

overlay = {
    "version": 0,
    "use-external-names": False,
    "roots": roots,
}

with open(overlay_yaml, "w", encoding="utf-8") as f:
    json.dump(overlay, f, indent=2)
PY

echo "$OVERLAY_YAML"
