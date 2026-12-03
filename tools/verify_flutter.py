#!/usr/bin/env python3
"""Static verification for the four Flutter apps (no Dart SDK required).

Checks per app:
  * balanced braces/brackets/parens (strings and comments stripped),
  * every relative / package-self import resolves to a real file,
  * identifiers used in a type position resolve locally or via an import
    (reports "declared elsewhere but not imported"),
  * `service.method(...)` calls resolve to a method declared on that class.

Usage:  python3 tools/verify_flutter.py [--app Delivery]
Exit code 1 on any finding.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APPS = ["Delivery", "Customer", "Vendor", "Admin"]

# Flutter/Dart SDK symbols that are never declared in project files.
SDK = {
    "Widget", "StatelessWidget", "StatefulWidget", "State", "BuildContext", "Key", "Color", "Colors",
    "TextStyle", "Text", "Column", "Row", "Center", "Container", "Padding", "SizedBox", "Expanded",
    "Flexible", "Wrap", "ListView", "SingleChildScrollView", "Scaffold", "AppBar", "MaterialApp",
    "Navigator", "MaterialPageRoute", "SnackBar", "ScaffoldMessenger", "Theme", "ThemeData", "ThemeMode",
    "MediaQuery", "LayoutBuilder", "SafeArea", "FutureBuilder", "StreamBuilder", "ValueNotifier",
    "ChangeNotifier", "Listenable", "AnimatedBuilder", "TextEditingController", "FocusNode", "Icon",
    "IconData", "Icons", "Card", "CardTheme", "ListTile", "Divider", "TextField", "TextFormField",
    "InputDecoration", "OutlineInputBorder", "BorderSide", "BorderRadius", "RoundedRectangleBorder",
    "BoxDecoration", "BoxConstraints", "BoxShape", "EdgeInsets", "EdgeInsetsGeometry", "Alignment",
    "MainAxisAlignment", "MainAxisSize", "CrossAxisAlignment", "TextAlign", "TextOverflow", "FontWeight",
    "TextDirection", "TextScaler", "TextInputType", "TextInputAction", "TextEditingValue", "TextSelection",
    "CircularProgressIndicator", "LinearProgressIndicator", "RefreshIndicator", "Drawer", "DrawerHeader",
    "Switch", "SwitchListTile", "Checkbox", "CheckboxListTile", "Radio", "ChoiceChip", "FilterChip", "Chip",
    "ChipThemeData", "TabBar", "TabController", "TabBarView", "Tab", "TabAlignment", "BottomNavigationBar",
    "NavigationBar", "NavigationDestination", "NavigationRail", "FloatingActionButton", "AlertDialog",
    "SimpleDialog", "DialogTheme", "showDialog", "showModalBottomSheet", "BottomSheetThemeData", "InkWell",
    "Material", "Ink", "Opacity", "AnimatedOpacity", "Transform", "ClipRRect", "CircleAvatar", "Image",
    "AssetImage", "NetworkImage", "DecorationImage", "Stack", "Positioned", "PositionedDirectional",
    "Spacer", "VerticalDivider", "Form", "FormField", "DropdownButtonFormField", "DropdownButton",
    "DropdownMenuItem", "PopupMenuItem", "PopupMenuButton", "SlideTransition", "FadeTransition",
    "ScaleTransition", "Animation", "AnimationController", "TickerProvider", "TickerProviderStateMixin",
    "SingleTickerProviderStateMixin", "Curve", "Curves", "Tween", "LinearGradient", "RadialGradient",
    "Gradient", "Paint", "Canvas", "CustomPainter", "CustomPaint", "GestureDetector", "Tooltip", "Badge",
    "FilledButton", "ElevatedButton", "OutlinedButton", "TextButton", "IconButton", "CloseButton",
    "BackButton", "GridView", "Table", "TableRow", "TableCell", "SliverGrid", "SliverList",
    "CustomScrollView", "ButtonStyle", "WidgetStateProperty", "WidgetStatePropertyAll",
    "WidgetStatePropertyAll", "OutlinedButtonThemeData", "FilledButtonThemeData", "TextButtonThemeData",
    "ElevatedButtonThemeData", "IconButtonThemeData", "AppBarTheme", "TextTheme", "SnackBarThemeData",
    "ProgressIndicatorThemeData", "SwitchThemeData", "Locale", "Directionality", "Localizations",
    "DefaultTabController", "PopScope", "WillPopScope", "PageView", "PageController", "StringBuffer",
    "Timer", "Stopwatch", "StreamSubscription", "Random", "Duration", "DateTime", "Uri", "List", "Map",
    "Set", "Future", "Stream", "Iterable", "String", "int", "double", "num", "bool", "Object", "dynamic",
    "void", "Null", "Exception", "Error", "Type", "Function", "Record", "Symbol", "BigInt", "RegExp",
    "Comparable", "Enum", "kDebugMode", "kReleaseMode", "kIsWeb", "defaultTargetPlatform",
    "TargetPlatform", "debugPrint", "runApp", "WidgetsFlutterBinding", "WidgetsBinding", "SchedulerBinding",
    "AppLifecycleState", "ValueChanged", "VoidCallback", "IndexedWidgetBuilder", "WidgetBuilder",
    "RouteObserver", "RouteSettings", "Route", "PageRouteBuilder", "CupertinoPageRoute", "ScrollController",
    "ScrollPhysics", "BouncingScrollPhysics", "ClampingScrollPhysics", "AlwaysScrollableScrollPhysics",
    "Axis", "AxisDirection", "StatefulBuilder", "Builder", "PreferredSize", "Size", "Offset", "Radius",
    "Border", "BoxShadow", "Align", "AlignmentDirectional", "ButtonSegment", "SegmentedButton", "Segment",
    "MapController", "RichAttributionWidget", "TextSourceAttribution", "Distance", "LengthUnit",
    "launchUrl", "LaunchMode", "FilePickerResult", "FilePicker", "FileType", "PlatformFile", "File",
    "Directory", "XFile", "ImagePicker", "ImageSource", "PlatformException", "MissingPluginException",
    "SocketException", "TimeoutException", "FormatException", "ClientException", "FontFeature",
    "TextHeightBehavior", "RefreshCallback", "AsyncCallback", "VisualDensity", "MaterialTapTargetSize",
    "HitTestBehavior", "Clip", "SystemUiOverlayStyle", "SystemChrome", "DeviceOrientation",
    "StatusBarBrightness", "StatusBarIconBrightness", "Brightness", "DateFormat", "NumberFormat",
    "BarChart", "LineChart", "PieChart", "PieChartData", "PieChartSectionData", "BarChartData",
    "BarChartGroupData", "BarChartRodData", "LineChartData", "LineChartBarData", "FlSpot", "FlGridData",
    "FlTitlesData", "FlBorderData", "SideTitles", "AxisTitles", "TitlesData", "ChartTitle",
    "TouchTooltipData", "GetTitlesWidget", "SideTitleWidget", "FlDotData", "LineTouchData", "BarTouchData",
    "Listenable.merge", "AnimatedContainer", "AnimatedCrossFade", "AnimatedSwitcher", "Hero",
    "IgnorePointer", "AbsorbPointer", "NotificationListener", "ScrollNotification",
    "ScrollUpdateNotification", "PrimaryScrollController", "AutomaticKeepAliveClientMixin",
    "SelectionArea", "Scrollbar", "ScrollbarThemeData", "SharedPreferences", "Firebase",
    "FirebaseMessaging", "RemoteMessage", "AuthorizationStatus", "LatLng", "FlutterMap", "MapOptions",
    "TileLayer", "MarkerLayer", "Marker", "Polyline", "PolylineLayer", "Geolocator", "Position",
    "LocationPermission", "LocationAccuracy", "FlutterSecureStorage", "AndroidOptions", "IOSOptions",
    "Immutable", "visibleForTesting", "ListQueue", "UnmodifiableListView", "Abstract",
    "TextSpan", "InlineSpan", "TextPainter", "Placeholder", "RichText", "StrutStyle", "TextWidthBasis",
    "Gradient", "SweepGradient", "ImageFilter", "MaskFilter", "BlurStyle", "Path", "RRect", "RRectBorder",
    "ValueKey", "GlobalKey", "UniqueKey", "ObjectKey", "AsyncSnapshot", "ConnectionState", "Snapshot",
    "StreamController", "Completer", "Ticker", "Zone", "Platform", "Process", "HttpClient",
    "Uint8List", "ByteData", "Buffer", "jsonDecode", "jsonEncode", "base64Decode", "base64Encode",
}

SERVICE_SUFFIXES = ("Service", "Controller", "ApiClient", "Repository", "Preferences")


def strip(text: str) -> str:
    """Remove comments and string literals so brace counting is trustworthy."""
    out, i, n = [], 0, len(text)
    while i < n:
        ch, nxt = text[i], text[i + 1] if i + 1 < n else ""
        if ch == "/" and nxt == "/":
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == "/" and nxt == "*":
            i += 2
            while i + 1 < n and not (text[i] == "*" and text[i + 1] == "/"):
                i += 1
            i += 2
            continue
        if ch in "\"'":
            triple = text[i:i + 3] in ('"""', "'''")
            quote = text[i:i + 3] if triple else ch
            i += len(quote)
            while i < n:
                if text.startswith(quote, i):
                    i += len(quote)
                    break
                if text[i] == "\\":
                    i += 2
                    continue
                if not triple and text[i] == "\n":
                    break
                i += 1
            out.append('""')
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def balance(path: Path, text: str) -> str | None:
    code = strip(text)
    pairs = {"{": "}", "(": ")", "[": "]"}
    stack: list[tuple[str, int]] = []
    for idx, ch in enumerate(code):
        if ch in pairs:
            stack.append((pairs[ch], idx))
        elif ch in "})]":
            if not stack:
                return f"unexpected {ch!r} at offset {idx}"
            expected, _pos = stack.pop()
            if expected != ch:
                return f"mismatched {ch!r} at line {code[:idx].count(chr(10)) + 1}"
    if stack:
        expected, pos = stack[-1]
        return f"unclosed {expected!r} at line {code[:pos].count(chr(10)) + 1}"
    return None


def declarations(path: Path) -> set[str]:
    text = path.read_text(encoding="utf-8", errors="replace")
    names: set[str] = set()
    names.update(re.findall(r"\bclass\s+(\w+)", text))
    names.update(re.findall(r"\b(?:enum|mixin|typedef|extension)\s+(\w+)", text))
    names.update(re.findall(r"^\s*(?:static\s+)?(?:const|final|var|late)\s+(?:[\w<>,\s?\[\]]+\s+)?(\w+)\s*[=;]", text, re.M))
    names.update(re.findall(r"^\s*(?:Future<[^>]*>|void|[A-Za-z_][\w<>?,\s]*?)\s+(\w+)\s*\(", text, re.M))
    return names


def methods_of(path: Path) -> set[str]:
    text = path.read_text(encoding="utf-8", errors="replace")
    found = set(re.findall(r"^\s{0,8}(?:static\s+)?(?:Future<[^>\n]*>|[A-Za-z_][\w<>?,\s\[\]]*?)\s+(?:get\s+)?([a-z_]\w*)\s*\(", text, re.M))
    found |= set(re.findall(r"^\s{0,8}(?:Future<[^>\n]*>|[A-Za-z_][\w<>?,\s\[\]]*?)\s+get\s+([a-z_]\w*)", text, re.M))
    found |= {"then", "catchError", "whenComplete", "toString", "hashCode", "runtimeType", "noSuchMethod",
              "addListener", "removeListener", "notifyListeners", "dispose", "length", "map", "toList"}
    return found


def check_app(app: str) -> list[str]:
    root = ROOT / "flutter" / app
    lib = root / "lib"
    if not lib.exists():
        return [f"{app}: lib/ missing"]
    pubspec = (root / "pubspec.yaml").read_text(encoding="utf-8")
    pkg = re.search(r"^name:\s*(\S+)", pubspec, re.M)
    pkg = pkg.group(1) if pkg else ""

    problems: list[str] = []
    provided: dict[str, list[Path]] = {}
    all_files = sorted(lib.rglob("*.dart"))
    for file in all_files:
        for name in declarations(file):
            provided.setdefault(name, []).append(file)

    for file in all_files:
        rel = file.relative_to(root)
        text = file.read_text(encoding="utf-8", errors="replace")

        issue = balance(file, text)
        if issue:
            problems.append(f"{app} {rel}: {issue}")

        imported: set[str] = set()
        imported_files: set[Path] = set()
        for imp in re.findall(r"^import\s+'([^']+)'", text, re.M):
            if imp.startswith("dart:"):
                continue
            if imp.startswith("package:"):
                if pkg and imp.startswith(f"package:{pkg}/"):
                    target = lib / imp.split("/", 1)[1]
                    if not target.exists():
                        problems.append(f"{app} {rel}: missing import {imp}")
                    else:
                        imported |= declarations(target)
                        imported_files.add(target.resolve())
                continue
            target = (file.parent / imp).resolve()
            if not target.exists():
                problems.append(f"{app} {rel}: missing import {imp}")
            else:
                imported |= declarations(target)
                imported_files.add(target)

        known = imported | declarations(file) | SDK
        for symbol in sorted(set(re.findall(r"(?<![\w.$])([A-Z][A-Za-z0-9_]{2,})\s*(?:\(|\.|\)|,)", strip(text)))):
            if symbol in known or symbol.startswith("_") or symbol.isupper():
                continue
            if symbol in provided:
                where = provided[symbol][0].relative_to(root).name
                problems.append(f"{app} {rel}: {symbol} used but not imported (declared in {where})")

        # service/controller method calls
        # One file may declare several widget classes that each hold a field with
        # the same name (`controller`) of a different type, so a field maps to a
        # *set* of candidate classes and a call is accepted if any of them
        # declares the method. Only unambiguous candidates are used.
        candidates: dict[str, set[str]] = {}
        for cls, field in re.findall(r"\b(\w+(?:" + "|".join(SERVICE_SUFFIXES) + r"))\s+(_?[a-z]\w*)\s*[;=]", text):
            candidates.setdefault(field, set()).add(cls)
        for cls, field in re.findall(r"(\w+)\s+([a-z]\w*)\s*=\s*\1\(", text):
            candidates.setdefault(field, set()).add(cls)

        for field, classes in candidates.items():
            declared: set[str] = set()
            resolved = False
            for cls in classes:
                files = provided.get(cls, [])
                if len(files) == 1 and files[0] in imported_files:
                    declared |= methods_of(files[0])
                    resolved = True
                elif len(files) == 1 and files[0] == file:
                    declared |= methods_of(files[0])
                    resolved = True
            if not resolved:
                continue
            for method in re.findall(rf"(?<![\w.]){re.escape(field)}\.(\w+)\s*\(", text):
                if method not in declared:
                    problems.append(f"{app} {rel}: {field}.{method}() not declared on its controller")

    return problems


def main(argv: list[str]) -> int:
    only = None
    if "--app" in argv:
        only = argv[argv.index("--app") + 1]
    apps = [only] if only else APPS
    total = 0
    for app in apps:
        problems = sorted(set(check_app(app)))
        for item in problems:
            print(item)
        files = len(list((ROOT / "flutter" / app / "lib").rglob("*.dart")))
        print(f"{app}: {files} files, {len(problems)} findings")
        total += len(problems)
    print(f"\ntotal findings: {total}")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
