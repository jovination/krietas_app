import '../../domain/models/admin.dart';
import '../../domain/models/brand.dart';
import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../services/sample_brand.dart';
import '../services/sample_data.dart';
import '../services/sample_earn.dart';

/// Only records associated with a device file are included in the catalog.
typedef RecordMap = Map<String, dynamic>;

bool containsDeviceFile(Object? value) {
  if (value is String) return value.startsWith('file:');
  if (value is Map) return value.values.any(containsDeviceFile);
  if (value is Iterable) return value.any(containsDeviceFile);
  return false;
}

List<RecordMap> records(RecordMap map, String key) =>
    (map[key] as List? ?? const []).cast<RecordMap>();

List<(String, String)> _pairs(List<dynamic> items) => [
  for (final item in items) (item[0] as String, item[1] as String),
];

RecordMap encodeWork(Work v) => {
  'photo': v.photo,
  'likes': v.likes,
  'title': v.title,
  'comments': v.comments,
  'files': v.files,
  'link': v.link,
};

Work decodeWork(RecordMap j) => Work(
  j['photo'],
  j['likes'],
  title: j['title'],
  comments: j['comments'],
  files: List<String>.from(j['files']),
  link: j['link'],
);

RecordMap encodeCampaign(Campaign v) => {
  'id': v.id,
  'title': v.title,
  'brand': v.brand.id,
  'photo': v.photo,
  'min': v.min,
  'max': v.max,
  'closes': v.closes,
  'category': v.category,
  'platforms': [for (final p in v.platforms) p.name],
  'creators': v.creators,
  'followers': v.followers,
  'brief': v.brief,
  'needs': v.needs,
  'contentTypes': v.contentTypes,
  'deadline': v.deadline,
  'minFollowers': v.minFollowers,
};

Campaign decodeCampaign(RecordMap j) => Campaign(
  id: j['id'],
  title: j['title'],
  brand: [
    ...Sample.people,
    ...SampleBrand.creators,
  ].firstWhere((p) => p.id == j['brand']),
  photo: j['photo'],
  min: j['min'],
  max: j['max'],
  closes: j['closes'],
  category: j['category'],
  platforms: [for (final p in j['platforms']) Platform.values.byName(p)],
  creators: j['creators'],
  followers: j['followers'],
  brief: j['brief'],
  needs: List<String>.from(j['needs']),
  contentTypes: List<String>.from(j['contentTypes']),
  deadline: j['deadline'],
  minFollowers: j['minFollowers'],
);

RecordMap encodeEarn(EarnCampaign v) => {
  'id': v.id,
  'title': v.title,
  'photo': v.photo,
  'brand': v.brand.id,
  'closes': v.closes.toIso8601String(),
  'brief': v.brief,
  'checklist': v.checklist,
  'views': v.views,
  'creators': v.creators,
  'platforms': [for (final p in v.platforms) p.name],
  'who': v.who.name,
  'minFollowers': v.minFollowers,
  'categories': v.categories,
  'payAfter': v.payAfter,
  'stage': v.stage.name,
  'joined': v.joined,
  'counted': v.counted,
  'note': v.note,
};

EarnCampaign decodeEarn(RecordMap j) => EarnCampaign(
  id: j['id'],
  title: j['title'],
  photo: j['photo'],
  brand: [
    SampleEarn.krietas,
    ...Sample.people,
  ].firstWhere((p) => p.id == j['brand']),
  closes: DateTime.parse(j['closes']),
  brief: j['brief'],
  checklist: List<String>.from(j['checklist']),
  views: j['views'],
  creators: j['creators'],
  platforms: [for (final p in j['platforms']) Platform.values.byName(p)],
  who: EarnWho.values.byName(j['who']),
  minFollowers: j['minFollowers'],
  categories: List<String>.from(j['categories']),
  payAfter: j['payAfter'],
  stage: EarnStage.values.byName(j['stage']),
  joined: j['joined'],
  counted: j['counted'],
  note: j['note'],
);

RecordMap encodeBrandCampaign(BrandCampaign v) => {
  'id': v.id,
  'campaign': encodeCampaign(v.campaign),
  'stage': v.stage.name,
  'places': v.places,
  'applications': v.applications,
  'note': v.note,
  'daysLeft': v.daysLeft,
  'approved': v.approved,
  'inviting': v.inviting,
};

BrandCampaign decodeBrandCampaign(RecordMap j) => BrandCampaign(
  id: j['id'],
  campaign: decodeCampaign(j['campaign']),
  stage: CampaignStage.values.byName(j['stage']),
  places: j['places'],
  applications: j['applications'],
  note: j['note'],
  daysLeft: j['daysLeft'],
  approved: j['approved'],
  inviting: j['inviting'],
);

RecordMap encodeJob(Job v) => {
  'id': v.id,
  'campaign': encodeCampaign(v.campaign),
  'price': v.price,
  'status': v.status.name,
  'when': v.when,
  'idea': v.idea,
  'change': v.change,
  'pastWork': v.pastWork,
  'note': v.note,
  'postedOn': v.postedOn,
  'link': v.link,
  'files': v.files,
  'version': v.version,
  'earlier': v.earlier,
};

Job decodeJob(RecordMap j) => Job(
  id: j['id'],
  campaign: decodeCampaign(j['campaign']),
  price: j['price'],
  status: JobStatus.values.byName(j['status']),
  when: j['when'],
  idea: j['idea'],
  change: j['change'],
  pastWork: List<String>.from(j['pastWork']),
  note: j['note'],
  postedOn: j['postedOn'],
  link: j['link'],
  files: List<String>.from(j['files']),
  // Saved before versions were kept.
  version: j['version'] ?? 1,
  earlier: [
    for (final files in j['earlier'] ?? const []) List<String>.from(files),
  ],
);

RecordMap encodeDelivery(Delivery v) => {
  'id': v.id,
  'campaign': encodeCampaign(v.campaign),
  'creator': v.creator.id,
  'price': v.price,
  'status': v.status.name,
  'when': v.when,
  'photo': v.photo,
  'cover': v.cover,
  'files': v.files,
  'version': v.version,
  'note': v.note,
  'revisionNote': v.revisionNote,
  'revisionTopics': v.revisionTopics,
  'revisionPhoto': v.revisionPhoto,
  'link': v.link,
  'rated': v.rated,
};

Delivery decodeDelivery(RecordMap j) => Delivery(
  id: j['id'],
  campaign: decodeCampaign(j['campaign']),
  creator: [
    ...Sample.people,
    ...SampleBrand.creators,
  ].firstWhere((p) => p.id == j['creator']),
  price: j['price'],
  status: JobStatus.values.byName(j['status']),
  when: j['when'],
  photo: j['photo'],
  cover: j['cover'],
  files: List<String>.from(j['files']),
  version: j['version'],
  note: j['note'],
  revisionNote: j['revisionNote'],
  revisionTopics: List<String>.from(j['revisionTopics']),
  revisionPhoto: j['revisionPhoto'],
  link: j['link'],
  rated: j['rated'],
);

RecordMap encodeChatMessage(ChatMessage v) => {
  'text': v.text,
  'mine': v.mine,
  'photo': v.photo,
  'file': v.file,
  'liked': v.liked,
  'edited': v.edited,
  'campaign': v.campaign == null ? null : encodeCampaign(v.campaign!),
  'campaignLabel': v.campaignLabel,
  'campaignRoute': v.campaignRoute,
};

ChatMessage decodeChatMessage(RecordMap j) => ChatMessage(
  j['text'],
  mine: j['mine'],
  photo: j['photo'],
  file: j['file'],
  liked: j['liked'],
  edited: j['edited'],
  campaign: j['campaign'] == null ? null : decodeCampaign(j['campaign']),
  campaignLabel: j['campaignLabel'],
  campaignRoute: j['campaignRoute'],
);

RecordMap encodeBusiness(Business v) => {
  'type': v.type,
  'name': v.name,
  'address': v.address,
  'industry': v.industry,
  'email': v.email,
  'phone': v.phone,
  'tin': v.tin,
  'nida': v.nida,
  'tinFile': v.tinFile,
  'nidaFile': v.nidaFile,
  'brela': v.brela,
  'brelaFile': v.brelaFile,
  'kyc': v.kyc.name,
  'badge': v.badge,
};

Business decodeBusiness(RecordMap j) => Business(
  type: j['type'],
  name: j['name'],
  address: j['address'],
  industry: j['industry'],
  email: j['email'],
  phone: j['phone'],
  tin: j['tin'],
  nida: j['nida'],
  tinFile: j['tinFile'],
  nidaFile: j['nidaFile'],
  brela: j['brela'],
  brelaFile: j['brelaFile'],
  kyc: Kyc.values.byName(j['kyc']),
  badge: j['badge'],
);

RecordMap encodeIdentityCheck(IdentityCheck v) => {
  'userId': v.userId,
  'name': v.name,
  'photo': v.photo,
  'number': v.number,
  'day': v.day,
  'when': v.when,
  'files': [
    for (final pair in v.files) [pair.$1, pair.$2],
  ],
  'identity': [
    for (final pair in v.identity) [pair.$1, pair.$2],
  ],
  'contact': [
    for (final pair in v.contact) [pair.$1, pair.$2],
  ],
  'socials': [
    for (final pair in v.socials) [pair.$1, pair.$2],
  ],
  'brand': v.brand,
  'kyc': v.kyc.name,
  'reviewed': v.reviewed,
  'reason': v.reason,
};

IdentityCheck decodeIdentityCheck(RecordMap j) => IdentityCheck(
  userId: j['userId'],
  name: j['name'],
  photo: j['photo'],
  number: j['number'],
  day: j['day'],
  when: j['when'],
  files: _pairs(j['files']),
  identity: _pairs(j['identity']),
  contact: _pairs(j['contact']),
  socials: _pairs(j['socials']),
  brand: j['brand'],
  kyc: Kyc.values.byName(j['kyc']),
  reviewed: j['reviewed'],
  reason: j['reason'],
);
