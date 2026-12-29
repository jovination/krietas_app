import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';
import '../../../core/kit.dart';
import '../../account/views/own_picture.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../earn/views/earn_creator_views.dart';
import '../view_models/submit_view_model.dart';

(String, Tone) jobBadge(JobStatus s) => switch (s) {
  JobStatus.pending => ('Pending', Tone.wait),
  JobStatus.accepted => ('Accepted', Tone.good),
  JobStatus.review => ('Under review', Tone.info),
  JobStatus.revision => ('Revision requested', Tone.wait),
  JobStatus.approved => ('Approved', Tone.good),
  JobStatus.notChosen => ('Not chosen', Tone.quiet),
};

/// Where a project of the creator opens.
String jobRoute(String campaign, JobStatus? status) => switch (status) {
  null || JobStatus.pending || JobStatus.notChosen => '/c/campaigns/$campaign',
  _ => '/c/work/$campaign',
};

/// One project: how far it is, what comes next and what it pays.
class JobCard extends StatelessWidget {
  const JobCard(this.job, {super.key});

  final Job job;

  /// Sent, accepted, work sent, approved.
  int get _done => switch (job.status) {
    JobStatus.notChosen => 0,
    JobStatus.pending => 1,
    JobStatus.accepted || JobStatus.revision => 2,
    JobStatus.review => 3,
    JobStatus.approved => 4,
  };

  String get _next => switch (job.status) {
    JobStatus.accepted when !job.funded => 'Waiting for payment',
    JobStatus.accepted when job.campaign.deadline.isEmpty => 'Send your work',
    JobStatus.accepted => 'Send work by ${job.campaign.closes}',
    JobStatus.review => 'The brand is reviewing',
    JobStatus.revision => 'A change is needed',
    _ when job.when.isEmpty => '',
    _ => job.when[0].toUpperCase() + job.when.substring(1),
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final (label, tone) = jobBadge(job.status);
    final c = job.campaign;
    final approved = job.status == JobStatus.approved;
    return SideCard(
      photo: c.photo.isEmpty ? c.brand.photo : c.photo,
      badge: approved ? null : StatusBadge(label, tone),
      mark: approved ? DoneMark(label) : null,
      onTap: () => context.push(jobRoute(c.id, job.status)),
      top: [
        KText(c.title, b(16), max: 1),
        KText(c.brand.name, r(14), color: k.muted, max: 1),
      ],
      bottom: [
        if (_done > 0)
          StepBars(_done, waiting: job.status == JobStatus.revision),
        const Gap(6),
        KText(tsh(job.price), b(14), max: 1),
        if (_next.isNotEmpty) KText(_next, r(13), color: k.muted, max: 1),
      ],
    );
  }
}

/// Everything the creator has going on, in one place.
class WorkTabs extends StatelessWidget {
  const WorkTabs(this.index, {super.key});

  final int index;

  @override
  Widget build(BuildContext context) => GlassTabs(
    const ['Applications', 'Deliverables'],
    index,
    (i) => i == index
        ? null
        : context.pushReplacement(i == 0 ? '/c/applications' : '/c/work'),
  );
}

class ApplicationsView extends StatefulWidget {
  const ApplicationsView({super.key});

  @override
  State<ApplicationsView> createState() => _ApplicationsViewState();
}

class _ApplicationsViewState extends State<ApplicationsView> {
  String _show = 'All';

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.creator,
    index: 1,
    child: LoadPage(
      keep: true,
      load: context.read<WorkRepository>().jobs,
      placeholder: Sample.jobs,
      builder: (context, all, loader) {
        final list = all
            .where((j) => !j.isWork)
            .where(
              (j) => switch (_show) {
                'Pending' => j.status == JobStatus.pending,
                'Accepted' => j.status == JobStatus.accepted,
                'Rejected' => j.status == JobStatus.notChosen,
                _ => true,
              },
            )
            .toList();
        return KPage(
          title: 'My work',
          bottomSpace: Room.bar,
          onBack: () => goBack(context, '/c'),
          onRefresh: loader.load,
          children: [
            const WorkTabs(0),
            ChipRow(
              items: const ['All', 'Pending', 'Accepted', 'Rejected'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (list.isEmpty)
              EmptyState(
                photos: const [
                  Photos.redPhone,
                  Photos.reach,
                  Photos.funkyPhone,
                ],
                title: 'Nothing sent yet',
                sub: 'Your proposals show here.',
                action: 'Browse campaigns',
                onAction: () => context.push('/c/campaigns'),
              ),
            MoreList([for (final j in list) JobCard(j)]),
          ],
        );
      },
    ),
  );
}

class DeliverablesView extends StatefulWidget {
  const DeliverablesView({super.key});

  @override
  State<DeliverablesView> createState() => _DeliverablesViewState();
}

class _DeliverablesViewState extends State<DeliverablesView> {
  String _show = 'All';

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.creator,
    index: 1,
    child: LoadPage(
      keep: true,
      load: context.read<WorkRepository>().jobs,
      placeholder: Sample.jobs,
      builder: (context, all, loader) {
        final list = all
            .where((j) => j.isWork)
            .where(
              (j) => switch (_show) {
                'Submitted' => j.status == JobStatus.review,
                'Revision' => j.status == JobStatus.revision,
                'Approved' => j.status == JobStatus.approved,
                _ => true,
              },
            )
            .toList();
        // Finished work comes last, under the videos that still run.
        final done = list.where((j) => j.status == JobStatus.approved);
        final open = list.where((j) => j.status != JobStatus.approved);
        return KPage(
          title: 'My work',
          bottomSpace: Room.bar,
          onBack: () => goBack(context, '/c'),
          onRefresh: loader.load,
          children: [
            const WorkTabs(1),
            ChipRow(
              items: const ['All', 'Submitted', 'Revision', 'Approved'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (list.isEmpty)
              KCard(
                padding: const EdgeInsets.symmetric(
                  vertical: 56,
                  horizontal: 30,
                ),
                [
                  Center(child: KText('Nothing here yet', b(18))),
                  KText(
                    'Work with this status shows here.',
                    r(14),
                    color: context.k.muted,
                    align: TextAlign.center,
                  ),
                ],
              ),
            if (open.isNotEmpty)
              MoreList(key: ValueKey('$_show open'), [
                for (final j in open) JobCard(j),
              ]),
            // Together, so nothing is left where there are no videos.
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_show == 'All') const MyEarnWork(),
                if (done.isNotEmpty)
                  MoreList(key: ValueKey('$_show done'), [
                    for (final j in done) JobCard(j),
                  ]),
              ],
            ),
          ],
        );
      },
    ),
  );
}

/// One project after it was accepted. What it shows depends on the stage.
class JobView extends StatelessWidget {
  const JobView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => LoadPage<Job?>(
    quick: true,
    load: () => context.read<WorkRepository>().job(id),
    placeholder: Sample.jobs.first,
    builder: (context, job, _) => job == null
        ? const _Gone()
        : job.status == JobStatus.approved
        ? _approved(context, job)
        : _open(context, job),
  );

  Widget _approved(BuildContext context, Job job) =>
      OwnPicture(Role.creator, (own) => _loved(context, job, own));

  Widget _loved(BuildContext context, Job job, String? own) => MomentPage(
    back: true,
    photo: own ?? Photos.hero,
    chipIcon: KIcons.moneyReceive,
    chipTitle: '+ TSH ${MoneyText.group(CreatorSplit(job.price).receives)}',
    chipSub: 'From ${job.campaign.brand.name}',
    title: 'They loved it',
    sub: 'Your payout is in your balance.',
    action: 'See my earnings',
    onAction: () => context.push('/c/earnings'),
    second: 'Add this to my portfolio',
    onSecond: () => context.push('/c/portfolio/add'),
  );

  Widget _open(BuildContext context, Job job) {
    final c = job.campaign;
    final receive =
        'TSH ${MoneyText.group(CreatorSplit(job.price).receives)} to your balance';
    final (label, tone) = jobBadge(job.status);
    return KPage(
      title: job.status == JobStatus.accepted
          ? 'Campaign status'
          : 'Deliverable',
      action: RoundBtn(
        KIcons.chatRoundDots,
        () => context.push('/c/chats/${c.brand.id}'),
        label: 'Message ${c.brand.name}',
        glass: true,
      ),
      footer: [
        switch (job.status) {
          JobStatus.review => Btn(
            'Update submission',
            () => context.push('/c/work/$id/submit'),
            kind: BtnKind.outline,
          ),
          JobStatus.revision => Btn(
            'Upload a new version',
            () => context.push('/c/work/$id/submit'),
          ),
          _ => Btn(
            'Submit your work',
            () => context.push('/c/work/$id/submit'),
          ),
        },
      ],
      children: [
        CampaignCover(c, label, tone: tone),
        ...switch (job.status) {
          JobStatus.review => [
            Timeline([
              (
                Stage.done,
                job.version > 1
                    ? 'Version ${job.version} sent'
                    : 'Sent for review',
                isSample(context) ? 'Today, 14:20' : _sentence(job.when),
              ),
              (
                Stage.now,
                'Brand review',
                'You’ll get a notification either way',
              ),
              (Stage.later, 'Payout', receive),
            ]),
            RowsCard(gap: 14, [
              if (job.note.isNotEmpty) Fact('Note to the brand', job.note),
              if (job.postedOn.isNotEmpty) Fact('Posted on', job.postedOn),
              for (final f in job.files)
                FileRow(
                  f,
                  sub: job.version > 1 ? 'Version ${job.version}' : 'File',
                  poster: c.photo,
                ),
              ..._earlier(job),
              if (job.link.isNotEmpty)
                LinkRow(
                  job.link,
                  sub: 'Content link',
                  icon: KIcons.link,
                  onTap: () => openPost(context, job.link, photo: c.photo),
                ),
            ]),
          ],
          JobStatus.revision => [
            _ChangeCard(job),
            KCard(title: 'Versions', [
              for (final f in job.files)
                FileRow(
                  f,
                  title: 'Version ${job.version}',
                  sub: f == 'Version ${job.version}'
                      ? isSample(context)
                            ? 'Sent 26 Dec, 14:20'
                            : _sentence(job.when)
                      : shortFile(f),
                  poster: c.photo,
                ),
              ..._earlier(job),
            ]),
          ],
          _ => [
            Timeline([
              (
                Stage.done,
                'Proposal accepted',
                'TSH ${MoneyText.group(job.price)} agreed',
              ),
              (
                Stage.done,
                'Project funds secured',
                'Held by Krietas until your work is approved',
              ),
              (
                Stage.now,
                'Make your content',
                c.deadline.isEmpty ? 'Closes when full' : 'Due ${c.deadline}',
              ),
              (
                Stage.later,
                'Brand review',
                'They approve or ask for a revision',
              ),
              (Stage.later, 'Payout', receive),
            ]),
          ],
        },
      ],
    );
  }
}

/// The versions sent before the current one, newest first.
List<Widget> _earlier(Job job) => [
  for (var i = job.earlier.length - 1; i >= 0; i--)
    for (final f in job.earlier[i])
      FileRow(
        f,
        title: 'Version ${i + 1}',
        sub: f == 'Version ${i + 1}' ? 'Sent before' : shortFile(f),
        poster: job.campaign.photo,
      ),
];

/// What the brand asked for, kept in sight while the new version is made.
class _ChangeCard extends StatelessWidget {
  const _ChangeCard(this.job);

  final Job job;

  @override
  Widget build(BuildContext context) => KCard([
    Row(
      spacing: 12,
      children: [
        Photo.round(job.campaign.brand.photo, 40),
        Expanded(
          child: TitleSub(
            'What needs to change',
            '${job.campaign.brand.name} · ${isSample(context) ? 'yesterday' : job.when}',
            subSize: 12,
          ),
        ),
      ],
    ),
    KText(job.change ?? '', r(14)),
  ]);
}

String _sentence(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

class _Gone extends StatelessWidget {
  const _Gone();

  @override
  Widget build(BuildContext context) => KPage(
    title: 'Campaign',
    children: [
      EmptyState(
        photos: const [Photos.redPhone, Photos.reach, Photos.funkyPhone],
        title: 'No project here',
        sub: 'Your accepted campaigns show under My work.',
        action: 'My work',
        onAction: () => context.go('/c/applications'),
      ),
    ],
  );
}

/// Three steps: files, where it is posted, check.
class SubmitWorkView extends StatelessWidget {
  const SubmitWorkView(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) => LoadPage<Job?>(
    load: () => context.read<WorkRepository>().job(id),
    placeholder: Sample.jobs.first,
    builder: (context, job, _) => job == null || !job.acceptsFiles
        ? const _Gone()
        : ChangeNotifierProvider(
            key: ValueKey(Skeleton.of(context)),
            create: (c) => SubmitViewModel(c.read(), job),
            child: const _SubmitSteps(),
          ),
  );
}

class _SubmitSteps extends StatefulWidget {
  const _SubmitSteps();

  @override
  State<_SubmitSteps> createState() => _SubmitStepsState();
}

class _SubmitStepsState extends State<_SubmitSteps> {
  int _step = 1;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SubmitViewModel>();
    final c = vm.job.campaign;
    void to(int s) => setState(() => _step = s);
    // A new version answers a change request, so the steps talk about that.
    final again = vm.job.status == JobStatus.revision;
    final version = vm.job.version + 1;
    Future<void> remove(String file) async {
      final yes = await confirm(
        context,
        title: 'Remove this file?',
        sub: 'It won’t be sent with this version.',
        action: 'Remove',
        quiet: true,
      );
      if (!yes || !context.mounted) return;
      vm.remove(file);
      toast(context, 'File removed');
    }

    return StepBack(
      step: _step,
      onStep: to,
      child: switch (_step) {
        1 => StepPage(
          key: const ValueKey(1),
          step: 1,
          of: 3,
          title: again ? 'Upload a new version' : 'Add your files',
          sub: again
              ? '${c.title} · Version $version'
              : 'Files for ${c.title} · ${c.brand.name}',
          next: 'Continue',
          enabled: vm.files.isNotEmpty,
          onNext: () => to(2),
          children: [
            if (again) _ChangeCard(vm.job),
            if (vm.files.isNotEmpty)
              FileGallery(
                vm.files,
                poster: c.photo,
                height: 420,
                tile: 200,
                onRemove: remove,
              ),
            Tap(
              label: vm.files.isEmpty ? 'Add a file' : 'Add another file',
              onTap: () async {
                final selected = await chooseAttachment(
                  context,
                  FileUse.deliverable,
                );
                if (context.mounted && selected != null) vm.addFile(selected);
              },
              child: Container(
                height: vm.files.isEmpty ? 160 : 86,
                decoration: BoxDecoration(
                  color: context.k.card,
                  border: Border.all(color: context.k.line),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 6,
                  children: [
                    const KIcon(KIcons.upload, size: 24),
                    KText(
                      vm.files.isEmpty ? 'Add a file' : 'Add another file',
                      b(15),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        2 => StepPage(
          key: const ValueKey(2),
          step: 2,
          of: 3,
          title: 'Where can they see it?',
          sub: 'Add the post link for ${c.title} if it is already live.',
          next: 'Continue',
          onNext: () => to(3),
          onBack: () => to(1),
          children: [
            VStack(10, [
              KText('Posted on', m(15)),
              TileRow([
                for (final (i, n) in const [
                  (KIcons.instagram, 'Instagram'),
                  (KIcons.tiktok, 'TikTok'),
                  (KIcons.clock, 'Not yet'),
                ])
                  IconTile(i, n, vm.place == n, () => vm.setPlace(n)),
              ]),
            ]),
            if (vm.place != 'Not yet')
              Field(
                'Content link',
                icon: KIcons.link,
                value: vm.link,
                keyboard: TextInputType.url,
                hint: vm.place == 'TikTok'
                    ? 'tiktok.com/@you/…'
                    : 'instagram.com/reel/…',
                onChanged: vm.setLink,
              ),
            Field(
              again ? 'What did you change?' : 'Note to the brand',
              value: vm.note,
              lines: 4,
              hint: 'Anything they should look at?',
              onChanged: vm.setNote,
            ),
          ],
        ),
        _ => StepPage(
          key: const ValueKey(3),
          step: 3,
          of: 3,
          title: 'One last look',
          sub: again
              ? 'Check it against what ${c.brand.name} asked to change.'
              : 'Check it against what the brand asked for.',
          next: again ? 'Submit new version' : 'Submit for review',
          busy: vm.sending,
          onBack: () => to(2),
          onNext: () async {
            try {
              await vm.send();
            } catch (_) {
              if (context.mounted) {
                toast(context, 'Could not submit. Your files are still here.');
              }
              return;
            }
            if (!context.mounted) return;
            toast(
              context,
              again ? 'Version $version sent for review' : 'Sent for review',
            );
            context.pop();
          },
          children: [
            FileGallery(vm.files, poster: c.photo),
            if (again) _ChangeCard(vm.job),
            KCard([
              Fact('Deliverable', c.title),
              Fact('Brand', c.brand.name),
              Fact('Posted on', vm.place),
              if (vm.place != 'Not yet' && vm.link.trim().isNotEmpty)
                Fact('Content link', vm.link.trim()),
              if (vm.note.trim().isNotEmpty)
                Fact('Note to the brand', vm.note.trim()),
            ]),
            KCard(padding: const EdgeInsets.all(18), [
              KText('What the brand asked for', b(16)),
              for (final n in c.needs) TickLine(n),
              Fact('Due', c.lastDay),
            ]),
            Note(
              '${c.brand.name} will approve it or ask for ${again ? 'another' : 'a'} change.',
              icon: KIcons.clock,
            ),
          ],
        ),
      },
    );
  }
}
