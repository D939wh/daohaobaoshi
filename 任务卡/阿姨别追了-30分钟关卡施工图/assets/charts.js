(function () {
  var style = getComputedStyle(document.documentElement);
  var accent = style.getPropertyValue('--accent').trim();
  var accent2 = style.getPropertyValue('--accent2').trim();
  var ink = style.getPropertyValue('--ink').trim();
  var muted = style.getPropertyValue('--muted').trim();
  var rule = style.getPropertyValue('--rule').trim();
  var bg2 = style.getPropertyValue('--bg2').trim();
  var danger = style.getPropertyValue('--danger').trim();

  var el = document.getElementById('chart-mood');
  if (!el || typeof echarts === 'undefined') return;

  var chart = echarts.init(el, null, { renderer: 'svg' });

  var beats = ['S0 书房', 'S1 校门', 'S2 前庭', 'S3 走廊', 'S4 教室', 'S5 走廊夜', 'S6 楼梯', 'S7 锅炉房', 'S8 连廊', 'S9 音乐教室', 'S10 总控', 'S11 大门', 'S12 终局'];
  var peak = [1.5, 3, 4.5, 6, 7.5, 7, 8.5, 7, 8.5, 8, 9, 9.5, 0.5];
  var settle = [1.5, 3, 4.5, 6, 6, 5, 5.5, 6.5, 5, 8, 9, 2, 0.5];

  chart.setOption({
    animation: false,
    backgroundColor: 'transparent',
    grid: { left: 46, right: 28, top: 56, bottom: 76 },
    tooltip: {
      trigger: 'axis',
      appendToBody: true,
      backgroundColor: bg2,
      borderColor: rule,
      textStyle: { color: ink, fontSize: 12 },
      formatter: function (ps) {
        var s = '<b>' + ps[0].axisValue + '</b>';
        ps.forEach(function (p) {
          s += '<br/>' + p.marker + p.seriesName + '：' + p.value;
        });
        return s;
      }
    },
    legend: {
      top: 8,
      left: 0,
      itemWidth: 14,
      itemHeight: 8,
      textStyle: { color: muted, fontSize: 11 },
      data: ['拍内峰值', '拍尾余温']
    },
    xAxis: {
      type: 'category',
      data: beats,
      boundaryGap: false,
      axisLine: { lineStyle: { color: rule } },
      axisTick: { show: false },
      axisLabel: { color: muted, fontSize: 11, interval: 0, rotate: 0 }
    },
    yAxis: {
      type: 'value',
      min: 0,
      max: 10,
      interval: 2,
      name: '紧张度',
      nameTextStyle: { color: muted, fontSize: 11, padding: [0, 0, 0, -10] },
      axisLine: { show: false },
      axisTick: { show: false },
      axisLabel: { color: muted, fontSize: 11 },
      splitLine: { lineStyle: { color: rule, type: 'dashed' } }
    },
    series: [
      {
        name: '拍内峰值',
        type: 'line',
        smooth: 0.35,
        symbol: 'circle',
        symbolSize: 6,
        data: peak,
        lineStyle: { color: accent, width: 3 },
        itemStyle: { color: accent },
        areaStyle: {
          color: {
            type: 'linear',
            x: 0, y: 0, x2: 0, y2: 1,
            colorStops: [
              { offset: 0, color: accent + '55' },
              { offset: 1, color: accent + '05' }
            ]
          }
        },
        markArea: {
          silent: true,
          itemStyle: { opacity: 0.07 },
          label: { show: true, position: 'insideTop', color: muted, fontSize: 11 },
          data: [
            [{ name: '第一幕 · 回来', xAxis: 'S0 书房', itemStyle: { color: accent2 } }, { xAxis: 'S4 教室' }],
            [{ name: '第二幕 · 往下', xAxis: 'S5 走廊夜', itemStyle: { color: danger } }, { xAxis: 'S7 锅炉房' }],
            [{ name: '第三幕 · 上去', xAxis: 'S8 连廊', itemStyle: { color: accent } }, { xAxis: 'S12 终局' }]
          ]
        },
        markLine: {
          silent: true,
          symbol: 'none',
          lineStyle: { color: muted + '66', type: 'dotted' },
          label: { color: muted, fontSize: 10, formatter: '安全线 5' },
          data: [{ yAxis: 5 }]
        }
      },
      {
        name: '拍尾余温',
        type: 'line',
        smooth: 0.35,
        symbol: 'emptyCircle',
        symbolSize: 4,
        data: settle,
        lineStyle: { color: accent2, width: 1.6, type: 'dashed' },
        itemStyle: { color: accent2 }
      }
    ]
  });

  window.addEventListener('resize', function () { chart.resize(); });
})();
