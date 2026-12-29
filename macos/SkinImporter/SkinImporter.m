// The Spotlight importer for skins (.wsz, .wal): who made one, which Finder
// shows among the file's details. The pictures are the Quick Look
// extensions' work.

#import <CoreFoundation/CFPlugInCOM.h>
#import <CoreServices/CoreServices.h>
#import <Foundation/Foundation.h>

#include "skin_preview.h"

// {6D0C2F5B-9A2E-4E57-B6C4-2B1F6E0E8A41}, the factory Info.plist names.
#define FACTORY_ID                                                       \
  CFUUIDGetConstantUUIDWithBytes(NULL, 0x6D, 0x0C, 0x2F, 0x5B, 0x9A, 0x2E, \
                                 0x4E, 0x57, 0xB6, 0xC4, 0x2B, 0x1F, 0x6E, \
                                 0x0E, 0x8A, 0x41)

typedef struct {
  MDImporterInterfaceStruct* interface;
  CFUUIDRef factory;
  ULONG references;
} Importer;

static ULONG AddReference(void* plugin) {
  return ++((Importer*)plugin)->references;
}

static ULONG Release(void* plugin) {
  Importer* importer = plugin;
  ULONG references = --importer->references;
  if (references == 0) {
    CFUUIDRef factory = importer->factory;
    free(importer->interface);
    free(importer);
    CFPlugInRemoveInstanceForFactory(factory);
    CFRelease(factory);
  }
  return references;
}

static HRESULT QueryInterface(void* plugin, REFIID iid, LPVOID* out) {
  CFUUIDRef wanted = CFUUIDCreateFromUUIDBytes(NULL, iid);
  Boolean known = CFEqual(wanted, kMDImporterInterfaceID) ||
                  CFEqual(wanted, IUnknownUUID);
  CFRelease(wanted);
  if (!known) {
    *out = NULL;
    return E_NOINTERFACE;
  }
  AddReference(plugin);
  *out = plugin;
  return S_OK;
}

static Boolean Import(void* plugin, CFMutableDictionaryRef attributes,
                      CFStringRef type, CFStringRef path) {
  @autoreleasepool {
    NSData* data = [NSData dataWithContentsOfFile:(__bridge NSString*)path
                                          options:NSDataReadingMappedIfSafe
                                            error:nil];
    char creator[512];
    if (data == nil || skin_preview_creator(data.bytes, data.length, creator,
                                            sizeof(creator)) != 0) {
      return FALSE;
    }
    NSString* name = [NSString stringWithUTF8String:creator];
    if (name == nil) return FALSE;
    NSMutableDictionary* into = (__bridge NSMutableDictionary*)attributes;
    into[(__bridge NSString*)kMDItemAuthors] = @[ name ];
    return TRUE;
  }
}

// The one symbol the system looks up, named by Info.plist.
__attribute__((visibility("default"))) void* SkinImporterFactory(
    CFAllocatorRef allocator, CFUUIDRef type) {
  if (!CFEqual(type, kMDImporterTypeID)) return NULL;
  MDImporterInterfaceStruct* interface = malloc(sizeof(*interface));
  *interface = (MDImporterInterfaceStruct){NULL, QueryInterface, AddReference,
                                           Release, Import};
  Importer* importer = malloc(sizeof(*importer));
  importer->interface = interface;
  importer->factory = CFRetain(FACTORY_ID);
  importer->references = 1;
  CFPlugInAddInstanceForFactory(importer->factory);
  return importer;
}
