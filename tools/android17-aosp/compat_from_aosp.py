#!/usr/bin/env python3
"""AOSP のソース（Java）の @ChangeId から、compat の設定（/system/etc/compatconfig/*.xml と同じ形）を作る。
   python3 compat_from_aosp.py 出力.xml ソース.java ...
"""
import re, sys
SDK = {"BASE": 1, "CUPCAKE": 3, "DONUT": 4, "ECLAIR": 5, "FROYO": 8, "GINGERBREAD": 9, "HONEYCOMB": 11, "ICE_CREAM_SANDWICH": 14,
       "JELLY_BEAN": 16, "JELLY_BEAN_MR1": 17, "JELLY_BEAN_MR2": 18, "KITKAT": 19, "LOLLIPOP": 21, "LOLLIPOP_MR1": 22, "M": 23,
       "N": 24, "N_MR1": 25, "O": 26, "O_MR1": 27, "P": 28, "Q": 29, "R": 30, "S": 31, "S_V2": 32, "TIRAMISU": 33,
       "UPSIDE_DOWN_CAKE": 34, "VANILLA_ICE_CREAM": 35, "BAKLAVA": 36, "CINNAMON_BUN": 37, "CUR_DEVELOPMENT": 10000}


def parse(srcs):
  items = []
  for f in srcs:
      s = open(f, encoding="utf-8", errors="replace").read()
      s = re.sub(r"/\*.*?\*/", " ", s, flags=re.S)
      s = re.sub(r"//[^\n]*", " ", s)
      for m in re.finditer(r"\blong\s+(\w+)\s*=\s*([0-9_]+)[lL]?\s*;", s):
          start = max(s.rfind(";", 0, m.start()), s.rfind("{", 0, m.start()), s.rfind("}", 0, m.start()))
          ann = s[start + 1:m.start()]
          if not re.search(r"@(?:[\w.]+\.)?ChangeId\b", ann):
              continue
          name, val = m.group(1), m.group(2).replace("_", "")
          attrs = {}
          if re.search(r"@Disabled\b", ann):
              attrs["disabled"] = "true"
          for kind, key in (("EnabledSince", "enableSinceTargetSdk"), ("EnabledAfter", "enableAfterTargetSdk")):
              mm = re.search(r"@" + kind + r"\s*\(\s*targetSdkVersion\s*=\s*([\w.]+)\s*\)", ann)
              if mm:
                  v = mm.group(1).split(".")[-1]
                  attrs[key] = str(SDK.get(v, v))
          if re.search(r"@LoggingOnly\b", ann):
              attrs["loggingOnly"] = "true"
          if re.search(r"@NoLogging\b", ann):
              attrs["noLogging"] = "true"
          if re.search(r"@Overridable\b", ann):
              attrs["overridable"] = "true"
          items.append((val, name, attrs))
  return items


def write(out, items):
    with open(out, "w", encoding="utf-8") as o:
        o.write("<?xml version='1.0' encoding='utf-8'?>\n<config>")
        for val, name, attrs in items:
            a = "".join(' %s="%s"' % (k, v) for k, v in sorted(attrs.items()))
            o.write('<compat-change%s id="%s" name="%s" />' % (a, val, name))
        o.write("</config>\n")


if __name__ == "__main__":
    items = parse(sys.argv[2:])
    write(sys.argv[1], items)
    print(sys.argv[1], len(items), "changes")
