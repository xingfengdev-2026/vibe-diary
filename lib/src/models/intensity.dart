const minIntensity = 1;
const maxIntensity = 10;

String intensityLabel(int value) => switch (value) {
      1 => '几乎不影响',
      2 => '很轻',
      3 => '轻度',
      4 => '偏轻',
      5 => '中等',
      6 => '偏重',
      7 => '明显',
      8 => '较强',
      9 => '很强',
      10 => '难忍',
      _ => '未分级',
    };
