import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:test/test.dart";

void main() {
  test("masks, vector masks, groups and styles are kept as they are", () {
    final png = Uint8List.fromList([1, 2, 3]);
    final mask = SkinMask(
      png,
      enabled: false,
      linked: false,
      density: 0.5,
      feather: 2,
    );
    const vector = SkinVectorMask(
      {"paths": <Object>[]},
      enabled: false,
      linked: false,
      density: 0.5,
      feather: 2,
      hides: true,
    );
    final group = SkinLayerGroup(
      id: 2,
      name: "inner",
      mask: mask,
      vector: vector,
      parent: const SkinLayerGroup(id: 1, name: "outer", opacity: 0.5),
    );
    final layer = SkinLayer(
      name: "a",
      png: png,
      mask: mask,
      vector: vector,
      clipped: true,
      group: group,
      workPath: const {"paths": <Object>[]},
      style: const {"effects": <String, Object>{}},
      blend: "multiply",
      locked: true,
    );
    final file = SkinStudioFile(
      SkinProject(kind: SkinKind.classic, name: "test"),
      layers: {
        "main.bmp": [layer],
      },
    );
    expect(file.version, 2);
    final read = SkinStudioFile.decode(file.encode())!;
    final other = read.layers["main.bmp"]!.single;
    expect(other.mask, mask);
    expect(other.mask.hashCode, mask.hashCode);
    expect(other.vector, vector);
    expect(other.vector.hashCode, vector.hashCode);
    expect(other.group, group);
    expect(other.group.hashCode, group.hashCode);
    expect(other.clipped, isTrue);
    expect(other.style, layer.style);
    expect(other.workPath, layer.workPath);
    expect((other.blend, other.locked), ("multiply", true));
  });
}
