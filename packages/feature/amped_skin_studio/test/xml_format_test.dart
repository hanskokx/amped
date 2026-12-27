import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/editor/xml_format.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  test("XML is indented by its elements, and only whitespace changes", () {
    const source =
        '<?xml version="1.0"?>\r\n'
        "<a>   \r\n"
        '<b x="<>/"\r\n'
        'y="1">\r\n'
        "\r\n"
        "\r\n"
        "<c/><d></d>\r\n"
        "      </b>\r\n"
        "<!-- <e>\r\n"
        "   kept -->\r\n"
        "</a>";
    const set =
        '<?xml version="1.0"?>\n'
        "<a>\n"
        '  <b x="<>/"\n'
        '    y="1">\n'
        "\n"
        "    <c/><d></d>\n"
        "  </b>\n"
        "  <!-- <e>\n"
        "   kept -->\n"
        "</a>\n";
    expect(formatXml(source), set);
    expect(formatXml(set), set);
    // Stray closing tags do not push lines off the left edge.
    expect(formatXml("</a>\n<b/>\n"), "</a>\n<b/>\n");
  });

  test("what a quoted value holds is left as it is", () {
    const source =
        "<a>\n"
        '<b t="one  \n'
        "   two  \n"
        "\n"
        "\n"
        'three"\n'
        "u='x\n"
        "  y'/>\n"
        "</a>\n";
    const set =
        "<a>\n"
        '  <b t="one  \n'
        "   two  \n"
        "\n"
        "\n"
        'three"\n'
        "    u='x\n"
        "  y'/>\n"
        "</a>\n";
    expect(formatXml(source), set);
  });

  test("the studio formats a skin's XML", () {
    final project = sampleProject()
      ..files.writeText("extra.xml", "<a>\n<b/>\n</a>\n");
    final c = SkinStudioController(project);
    addTearDown(c.dispose);
    c.format("extra.xml");
    expect(c.textOf("extra.xml"), "<a>\n  <b/>\n</a>\n");
  });
}
