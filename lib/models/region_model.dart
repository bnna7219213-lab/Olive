/// 日本行政区域数据
/// 层级: 国家 → 都道府县 → 市 → 区/町/村
///
/// 日本共有47个都道府县：
/// 1都 (东京都) + 1道 (北海道) + 2府 (大阪府、京都府) + 43县

class RegionNode {
  final String name;
  final List<RegionNode> children;
  const RegionNode(this.name, [this.children = const []]);

  /// 从混合列表创建（支持 String 和 RegionNode）
  factory RegionNode.fromList(String name, List<dynamic> items) {
    return RegionNode(
      name,
      items.map((e) => e is RegionNode ? e : RegionNode(e as String)).toList(),
    );
  }
}

/// 日本都道府县数据（47个都道府县）
final List<RegionNode> japanRegions = [
  // ─── 北海道地方 ───
  RegionNode('北海道', [
    RegionNode.fromList('札幌市', ['中央区', '北区', '东区', '白石区', '丰平区', '南区', '西区', '厚别区', '手稻区', '清田区']),
    RegionNode.fromList('旭川市', ['旭川市']),
    RegionNode.fromList('函馆市', ['函馆市']),
    RegionNode.fromList('小樽市', ['小樽市']),
    RegionNode.fromList('室兰市', ['室兰市']),
    RegionNode.fromList('北见市', ['北见市']),
    RegionNode.fromList('带广市', ['带广市']),
    RegionNode.fromList('钏路市', ['钏路市']),
    RegionNode.fromList('夕张市', ['夕张市']),
    RegionNode('余市郡'),
    RegionNode('虻田郡'),
  ]),

  // ─── 东北地方 ───
  RegionNode('青森县', [
    RegionNode.fromList('青森市', ['青森市']),
    RegionNode.fromList('弘前市', ['弘前市']),
    RegionNode.fromList('八户市', ['八户市']),
    RegionNode.fromList('黑石市', ['黑石市']),
  ]),
  RegionNode('岩手县', [
    RegionNode.fromList('盛冈市', ['盛冈市']),
    RegionNode.fromList('宫古市', ['宫古市']),
    RegionNode.fromList('大船渡市', ['大船渡市']),
  ]),
  RegionNode('宫城县', [
    RegionNode.fromList('仙台市', ['青叶区', '宫城野区', '若林区', '太白区', '泉区']),
    RegionNode.fromList('石卷市', ['石卷市']),
    RegionNode.fromList('气仙沼市', ['气仙沼市']),
  ]),
  RegionNode('秋田县', [
    RegionNode.fromList('秋田市', ['秋田市']),
    RegionNode.fromList('能代市', ['能代市']),
  ]),
  RegionNode('山形县', [
    RegionNode.fromList('山形市', ['山形市']),
    RegionNode.fromList('米泽市', ['米泽市']),
  ]),
  RegionNode('福岛县', [
    RegionNode.fromList('福岛市', ['福岛市']),
    RegionNode.fromList('会津若松市', ['会津若松市']),
    RegionNode.fromList('郡山市', ['郡山市']),
  ]),

  // ─── 关东地方 ───
  RegionNode('东京都', [
    RegionNode.fromList('千代田区', ['千代田区']),
    RegionNode.fromList('中央区', ['中央区']),
    RegionNode.fromList('港区', ['港区']),
    RegionNode.fromList('新宿区', ['新宿区']),
    RegionNode.fromList('文京区', ['文京区']),
    RegionNode.fromList('台东区', ['台东区']),
    RegionNode.fromList('墨田区', ['墨田区']),
    RegionNode.fromList('江东区', ['江东区']),
    RegionNode.fromList('品川区', ['品川区']),
    RegionNode.fromList('目黑区', ['目黑区']),
    RegionNode.fromList('大田区', ['大田区']),
    RegionNode.fromList('世田谷区', ['世田谷区']),
    RegionNode.fromList('涩谷区', ['涩谷区']),
    RegionNode.fromList('中野区', ['中野区']),
    RegionNode.fromList('杉并区', ['杉并区']),
    RegionNode.fromList('丰岛区', ['丰岛区']),
    RegionNode.fromList('北区', ['北区']),
    RegionNode.fromList('荒川区', ['荒川区']),
    RegionNode.fromList('板桥区', ['板桥区']),
    RegionNode.fromList('练马区', ['练马区']),
    RegionNode.fromList('足立区', ['足立区']),
    RegionNode.fromList('葛饰区', ['葛饰区']),
    RegionNode.fromList('江户川区', ['江户川区']),
    RegionNode.fromList('八王子市', ['八王子市']),
    RegionNode.fromList('立川市', ['立川市']),
    RegionNode.fromList('武藏野市', ['武藏野市']),
  ]),
  RegionNode('神奈川县', [
    RegionNode.fromList('横滨市', ['鹤见区', '神奈川区', '西区', '中区', '南区', '保土谷区', '矶子区', '金泽区', '港北区', '户冢区', '港南区', '旭区', '绿区', '青叶区', '都筑区']),
    RegionNode.fromList('川崎市', ['川崎区', '幸区', '中原区', '高津区', '多摩区', '宫前区', '麻生区']),
    RegionNode.fromList('相模原市', ['绿区', '中央区', '南区']),
    RegionNode.fromList('横须贺市', ['横须贺市']),
    RegionNode.fromList('平冢市', ['平冢市']),
  ]),
  RegionNode('埼玉县', [
    RegionNode.fromList('埼玉市', ['西区', '北区', '大宫区', '见沼区', '中央区', '樱区', '浦和区', '南区', '绿区', '岩槻区']),
    RegionNode.fromList('川口市', ['川口市']),
    RegionNode.fromList('所泽市', ['所泽市']),
    RegionNode.fromList('越谷市', ['越谷市']),
  ]),
  RegionNode('千叶县', [
    RegionNode.fromList('千叶市', ['中央区', '花见川区', '稻毛区', '若叶区', '绿区', '美滨区']),
    RegionNode.fromList('船桥市', ['船桥市']),
    RegionNode.fromList('松户市', ['松户市']),
    RegionNode.fromList('市川市', ['市川市']),
  ]),
  RegionNode('茨城县', [
    RegionNode.fromList('水户市', ['水户市']),
    RegionNode.fromList('日立市', ['日立市']),
    RegionNode.fromList('筑波市', ['筑波市']),
  ]),
  RegionNode('栃木县', [
    RegionNode.fromList('宇都宫市', ['宇都宫市']),
    RegionNode.fromList('小山市', ['小山市']),
  ]),
  RegionNode('群马县', [
    RegionNode.fromList('前桥市', ['前桥市']),
    RegionNode.fromList('高崎市', ['高崎市']),
  ]),

  // ─── 中部地方 ───
  RegionNode('新潟县', [
    RegionNode.fromList('新潟市', ['北区', '东区', '中央区', '江南区', '秋叶区', '南区', '西区', '西蒲区']),
    RegionNode.fromList('长冈市', ['长冈市']),
  ]),
  RegionNode('富山县', [
    RegionNode.fromList('富山市', ['富山市']),
  ]),
  RegionNode('石川县', [
    RegionNode.fromList('金泽市', ['金泽市']),
  ]),
  RegionNode('福井县', [
    RegionNode.fromList('福井市', ['福井市']),
  ]),
  RegionNode('山梨县', [
    RegionNode.fromList('甲府市', ['甲府市']),
  ]),
  RegionNode('长野县', [
    RegionNode.fromList('长野市', ['长野市']),
    RegionNode.fromList('松本市', ['松本市']),
  ]),
  RegionNode('岐阜县', [
    RegionNode.fromList('岐阜市', ['岐阜市']),
    RegionNode.fromList('大垣市', ['大垣市']),
  ]),
  RegionNode('静冈县', [
    RegionNode.fromList('静冈市', ['葵区', '骏河区', '清水区']),
    RegionNode.fromList('滨松市', ['中区', '东区', '西区', '南区', '北区', '滨名区']),
    RegionNode.fromList('沼津市', ['沼津市']),
  ]),
  RegionNode('爱知县', [
    RegionNode.fromList('名古屋市', ['千种区', '东区', '北区', '西区', '中村区', '中区', '昭和区', '瑞穗区', '热田区', '中川区', '港区', '南区', '守山区', '绿区', '名东区', '天白区']),
    RegionNode.fromList('丰桥市', ['丰桥市']),
    RegionNode.fromList('冈崎市', ['冈崎市']),
    RegionNode.fromList('一宫市', ['一宫市']),
    RegionNode.fromList('丰田市', ['丰田市']),
  ]),
  RegionNode('三重县', [
    RegionNode.fromList('津市', ['津市']),
    RegionNode.fromList('四日市市', ['四日市市']),
  ]),

  // ─── 近畿地方 ───
  RegionNode('滋贺县', [
    RegionNode.fromList('大津市', ['大津市']),
    RegionNode.fromList('彦根市', ['彦根市']),
  ]),
  RegionNode('京都府', [
    RegionNode.fromList('京都市', ['北区', '上京区', '左京区', '中京区', '下京区', '南区', '右京区', '伏见区', '山科区', '东山区', '西京区']),
    RegionNode.fromList('宇治市', ['宇治市']),
  ]),
  RegionNode('大阪府', [
    RegionNode.fromList('大阪市', ['都岛区', '福岛区', '此花区', '西区', '港区', '大正区', '天王寺区', '浪速区', '西淀川区', '东淀川区', '东成区', '生野区', '旭区', '城东区', '阿倍野区', '住吉区', '东住吉区', '西成区', '淀川区', '鹤见区', '住之江区', '平野区', '北区', '中央区']),
    RegionNode.fromList('堺市', ['堺区', '中区', '东区', '西区', '南区', '北区', '美原区']),
    RegionNode.fromList('丰中市', ['丰中市']),
    RegionNode.fromList('高槻市', ['高槻市']),
    RegionNode.fromList('枚方市', ['枚方市']),
  ]),
  RegionNode('兵库县', [
    RegionNode.fromList('神户市', ['东灘区', '滩区', '中央区', '兵库区', '北区', '长田区', '须磨区', '垂水区', '西区']),
    RegionNode.fromList('姬路市', ['姬路市']),
    RegionNode.fromList('西宫市', ['西宫市']),
  ]),
  RegionNode('奈良县', [
    RegionNode.fromList('奈良市', ['奈良市']),
  ]),
  RegionNode('和歌山县', [
    RegionNode.fromList('和歌山市', ['和歌山市']),
  ]),

  // ─── 中国地方 ───
  RegionNode('鸟取县', [
    RegionNode.fromList('鸟取市', ['鸟取市']),
  ]),
  RegionNode('岛根县', [
    RegionNode.fromList('松江市', ['松江市']),
  ]),
  RegionNode('冈山县', [
    RegionNode.fromList('冈山市', ['北区', '中区', '东区', '南区']),
    RegionNode.fromList('仓敷市', ['仓敷市']),
  ]),
  RegionNode('广岛县', [
    RegionNode.fromList('广岛市', ['中区', '东区', '南区', '西区', '安佐南区', '安佐北区', '安艺区', '佐伯区']),
    RegionNode.fromList('吴市', ['吴市']),
    RegionNode.fromList('福山市', ['福山市']),
  ]),
  RegionNode('山口县', [
    RegionNode.fromList('山口市', ['山口市']),
    RegionNode.fromList('下关市', ['下关市']),
  ]),

  // ─── 四国地方 ───
  RegionNode('德岛县', [
    RegionNode.fromList('德岛市', ['德岛市']),
  ]),
  RegionNode('香川县', [
    RegionNode.fromList('高松市', ['高松市']),
  ]),
  RegionNode('爱媛县', [
    RegionNode.fromList('松山市', ['松山市']),
  ]),
  RegionNode('高知县', [
    RegionNode.fromList('高知市', ['高知市']),
  ]),

  // ─── 九州地方 ───
  RegionNode('福冈县', [
    RegionNode.fromList('福冈市', ['东区', '博多区', '中央区', '南区', '西区', '城南区', '早良区']),
    RegionNode.fromList('北九州市', ['门司区', '若松区', '户畑区', '小仓北区', '小仓南区', '八幡东区', '八幡西区']),
    RegionNode.fromList('久留米市', ['久留米市']),
  ]),
  RegionNode('佐贺县', [
    RegionNode.fromList('佐贺市', ['佐贺市']),
  ]),
  RegionNode('长崎县', [
    RegionNode.fromList('长崎市', ['长崎市']),
    RegionNode.fromList('佐世保市', ['佐世保市']),
  ]),
  RegionNode('熊本县', [
    RegionNode.fromList('熊本市', ['中央区', '东区', '西区', '南区', '北区']),
  ]),
  RegionNode('大分县', [
    RegionNode.fromList('大分市', ['大分市']),
  ]),
  RegionNode('宫崎县', [
    RegionNode.fromList('宫崎市', ['宫崎市']),
  ]),
  RegionNode('鹿儿岛县', [
    RegionNode.fromList('鹿儿岛市', ['鹿儿岛市']),
  ]),
  RegionNode('冲绳县', [
    RegionNode.fromList('那霸市', ['那霸市']),
    RegionNode.fromList('冲绳市', ['冲绳市']),
  ]),
];

/// 地区路径模型（从顶到底的完整路径）
class RegionPath {
  final String country;   // 国家
  final String prefecture; // 都道府县
  final String city;      // 市
  final String district;  // 区/町/村

  const RegionPath({
    this.country = '日本',
    required this.prefecture,
    this.city = '',
    this.district = '',
  });

  /// 展示文本（例如：东京都涩谷区）
  String get displayName {
    final parts = [country, prefecture];
    if (city.isNotEmpty) parts.add(city);
    if (district.isNotEmpty) parts.add(district);
    return parts.join(' · ');
  }

  /// 简短名称
  String get shortName {
    final parts = [prefecture];
    if (city.isNotEmpty) parts.add(city);
    if (district.isNotEmpty) parts.add(district);
    return parts.join(' ');
  }

  /// 存储用路径字符串
  String get path => [country, prefecture, city, district]
      .where((s) => s.isNotEmpty)
      .join('/');

  factory RegionPath.fromPath(String path) {
    final parts = path.split('/');
    return RegionPath(
      country: parts.isNotEmpty ? parts[0] : '日本',
      prefecture: parts.length > 1 ? parts[1] : '',
      city: parts.length > 2 ? parts[2] : '',
      district: parts.length > 3 ? parts[3] : '',
    );
  }

  Map<String, dynamic> toJson() => {
    'country': country,
    'prefecture': prefecture,
    'city': city,
    'district': district,
    'path': path,
  };

  factory RegionPath.fromJson(Map<String, dynamic> json) => RegionPath(
    country: json['country'] as String? ?? '日本',
    prefecture: json['prefecture'] as String? ?? '',
    city: json['city'] as String? ?? '',
    district: json['district'] as String? ?? '',
  );
}
