import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../domain/models/models.dart';
import '../ui/core/kit.dart';
import '../ui/features/account/views/badge_views.dart';
import '../ui/features/account/views/invite_views.dart';
import '../ui/features/account/views/settings_views.dart';
import '../ui/features/account/views/verification_views.dart';
import '../ui/features/admin/views/admin_money_views.dart';
import '../ui/features/admin/views/admin_numbers_views.dart';
import '../ui/features/admin/views/admin_people_views.dart';
import '../ui/features/admin/views/assistant_views.dart';
import '../ui/features/admin/views/platform_views.dart';
import '../ui/features/brand/views/brand_money_views.dart';
import '../ui/features/brand/views/brand_profile_views.dart';
import '../ui/features/brand/views/manage_views.dart';
import '../ui/features/brand/views/post_views.dart';
import '../ui/features/brand/views/work_review_views.dart';
import '../ui/features/campaigns/views/campaign_views.dart';
import '../ui/features/campaigns/views/story_view.dart';
import '../ui/features/chats/views/chat_views.dart';
import '../ui/features/creator_home/views/creator_home_view.dart';
import '../ui/features/creator_home/views/home_sections.dart';
import '../ui/features/discover/views/discover_views.dart';
import '../ui/features/earn/views/earn_campaign_views.dart';
import '../ui/features/earn/views/earn_create_views.dart';
import '../ui/features/earn/views/earn_creator_views.dart';
import '../ui/features/earn/views/earn_record_view.dart';
import '../ui/features/earn/views/earn_review_views.dart';
import '../ui/features/guest/views/guest_views.dart';
import '../ui/features/money/views/money_views.dart';
import '../ui/features/money/views/unused_money_views.dart';
import '../ui/features/profile/views/profile_views.dart';
import '../ui/features/setup/view_models/setup_view_model.dart';
import '../ui/features/setup/views/setup_views.dart';
import '../ui/features/sign_in/views/sign_in_view.dart';
import '../ui/features/welcome/views/intro_view.dart';
import '../ui/features/welcome/views/welcome_view.dart';
import '../ui/features/work/views/work_views.dart';
import '../ui/features/socials/view_models/socials_view_model.dart';
import 'build_config.dart';
import 'phone_alerts.dart';
import 'session.dart';
import 'web_links.dart';

GoRouter buildRouter(Session session, {String start = '/'}) => GoRouter(
  initialLocation: start,
  refreshListenable: session,
  redirect: (context, state) {
    final at = state.uri.path;
    // This version is too old, so nothing else opens.
    if (session.update != null) return at == '/update' ? null : '/update';
    // A page of krietas.com that opened the app.
    if (webLink(state.uri, session.role) case final page?) return page;
    // Someone who is signed in has nothing to wait for on the opening page.
    if (at == '/' && session.role != null) return session.home;
    final private = RegExp(r'^/[cba](/|$)').hasMatch(at);
    final signIn = RegExp(r'^/(welcome|login|sign-up|intro|guest)')
        .hasMatch(at);
    if (private && session.role == null) return '/welcome';
    if (private && !at.startsWith(session.home)) return session.home;
    if (signIn && session.role != null) {
      final campaign = state.uri.queryParameters['campaign'];
      return campaign != null && session.role == Role.creator
          ? '/c/campaigns/${Uri.encodeComponent(campaign)}'
          : session.home;
    }
    return null;
  },
  errorBuilder: (context, state) => const NotReadyView(),
  routes: [
    GoRoute(path: '/', pageBuilder: (c, s) => _fade(c, s, const SplashView())),
    GoRoute(
      path: '/intro',
      pageBuilder: (c, s) => _fade(
        c,
        s,
        IntroView(
          first: int.tryParse(s.uri.queryParameters['page'] ?? '') ?? 0,
        ),
      ),
    ),
    GoRoute(
      path: '/welcome',
      pageBuilder: (c, s) => _fade(c, s, const WelcomeView()),
    ),
    GoRoute(path: '/update', builder: (_, _) => const UpdateView()),
    GoRoute(path: '/admin-web', builder: (_, _) => const AdminOnWebView()),
    GoRoute(
      path: '/campaigns/:id',
      redirect: (_, s) =>
          '${session.role == null
              ? '/guest/campaigns'
              : session.role == Role.creator
              ? '/c/campaigns'
              : '${session.home}/public'}/${Uri.encodeComponent(s.id)}',
    ),
    GoRoute(
      path: '/invite/:id',
      redirect: (_, s) =>
          Uri(path: '/invited', queryParameters: {'from': s.id}).toString(),
    ),
    GoRoute(
      path: '/invited',
      builder: (_, s) => InvitedView(
        inviterId: s.uri.queryParameters['from'] ?? '',
        code: s.uri.queryParameters['code'] ?? '',
      ),
    ),
    GoRoute(path: '/sign-up', builder: (_, _) => const SignInView(isNew: true)),
    GoRoute(
      path: '/login',
      builder: (_, _) => const SignInView(isNew: false),
      routes: [
        GoRoute(
          path: 'authenticator',
          builder: (_, _) => const AuthenticatorView(),
        ),
      ],
    ),
    ShellRoute(
      builder: (_, _, child) => MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (c) => SetupViewModel(sample: isSample(c)),
          ),
          ChangeNotifierProvider(
            create: (c) => SocialsViewModel(c.read(), fresh: isSample(c)),
          ),
        ],
        child: child,
      ),
      routes: [
        GoRoute(path: '/setup/role', builder: (_, _) => const ChooseRoleView()),
        GoRoute(
          path: '/setup/profile',
          builder: (_, _) => const SetupProfileView(),
        ),
        GoRoute(
          path: '/setup/socials',
          builder: (_, _) => const SetupSocialsView(),
        ),
        GoRoute(
          path: '/setup/portfolio',
          builder: (_, _) => const SetupPortfolioView(),
        ),
        GoRoute(
          path: '/setup/identity',
          builder: (_, _) => const SetupIdentityView(),
        ),
        GoRoute(
          path: '/setup/brand',
          builder: (_, _) => const SetupBrandView(),
          routes: [
            GoRoute(path: 'ready', builder: (_, _) => const BrandReadyView()),
          ],
        ),
        GoRoute(
          path: '/setup/ready',
          builder: (_, s) =>
              SetupReadyView(later: s.uri.queryParameters.containsKey('later')),
        ),
        GoRoute(
          path: '/setup/passkey',
          builder: (_, _) => const PasskeyMomentView(),
        ),
      ],
    ),
    GoRoute(
      path: '/guest',
      pageBuilder: (c, s) => _tab(c, s, const GuestFeedView()),
    ),
    GoRoute(
      path: '/guest/campaigns',
      pageBuilder: (c, s) => _tab(c, s, const BrowseCampaignsView(guest: true)),
      routes: [
        GoRoute(
          path: ':id',
          builder: (_, s) => CampaignDetailView(s.id, guest: true),
        ),
      ],
    ),
    GoRoute(path: '/terms', builder: (_, _) => const TermsView()),
    GoRoute(path: '/support', builder: (_, _) => const SupportView()),
    GoRoute(
      path: '/help',
      builder: (_, _) => const HelpView(),
      routes: [GoRoute(path: ':id', builder: (_, s) => HelpArticleView(s.id))],
    ),
    GoRoute(
      path: '/setup/notifications',
      builder: (c, _) => MomentPage(
        photo: Photos.limeCase,
        chipIcon: KIcons.bell,
        chipTitle: 'A brand replied',
        chipSub: 'Just now',
        title: 'Hear it first',
        sub: 'We’ll tell you when a brand replies or money arrives.',
        action: 'Turn on notifications',
        onAction: () async {
          await c.read<PhoneAlerts>().turnOn();
          if (!c.mounted) return;
          c.go(c.read<Session>().finishEntry(c.read<Session>().home));
        },
        second: 'Not now',
        onSecond: () =>
            c.go(c.read<Session>().finishEntry(c.read<Session>().home)),
      ),
    ),
    GoRoute(
      path: '/guest/work-full',
      builder: (_, s) => WorkFullView(selection: s.extra as WorkSelection?),
    ),
    GoRoute(path: '/people/:id', builder: (_, s) => PersonView(s.id)),
    ShellRoute(
      pageBuilder: (c, s, child) =>
          _fade(c, s, RoleShell(role: Role.creator, child: child)),
      routes: [
        GoRoute(
          path: '/c',
          pageBuilder: (c, s) => _tab(c, s, const CreatorHomeView()),
          routes: [
            GoRoute(
              path: 'menu',
              pageBuilder: (_, s) =>
                  _side(s, const Scaffold(body: MenuPanel(role: Role.creator))),
            ),
            GoRoute(
              path: 'campaigns',
              pageBuilder: (c, s) => _tab(c, s, const BrowseCampaignsView()),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, s) => CampaignDetailView(s.id),
                  routes: [
                    GoRoute(path: 'apply', builder: (_, s) => ApplyView(s.id)),
                    GoRoute(
                      path: 'sent',
                      builder: (_, s) =>
                          ProposalSentView(s.id, s.number('price')),
                    ),
                    GoRoute(
                      path: 'story',
                      builder: (_, s) => CampaignStoryView(s.id),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: 'applications',
              pageBuilder: (c, s) => _tab(c, s, const ApplicationsView()),
            ),
            GoRoute(
              path: 'work',
              pageBuilder: (c, s) => _tab(c, s, const DeliverablesView()),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, s) => JobView(s.id),
                  routes: [
                    GoRoute(
                      path: 'submit',
                      builder: (_, s) => SubmitWorkView(s.id),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(path: 'earnings', builder: (_, _) => const EarningsView()),
            GoRoute(
              path: 'transactions',
              builder: (_, _) => const TransactionsView(),
            ),
            GoRoute(
              path: 'withdrawals',
              builder: (_, _) => const WithdrawalsView(),
            ),
            GoRoute(path: 'payments', builder: (_, _) => const PaymentsView()),
            GoRoute(
              path: 'withdraw',
              builder: (_, _) => const WithdrawView(),
              routes: [
                GoRoute(
                  path: 'sent',
                  builder: (_, s) =>
                      WithdrawSentView(s.uri.queryParameters['id']),
                ),
              ],
            ),
            GoRoute(
              path: 'profile',
              pageBuilder: (c, s) => _tab(c, s, const MyProfileView()),
              routes: [
                GoRoute(
                  path: 'edit',
                  builder: (_, _) => const EditProfileView(),
                ),
              ],
            ),
            GoRoute(path: 'price', builder: (_, _) => const PriceRangeView()),
            GoRoute(
              path: 'portfolio/add',
              builder: (_, _) => const AddWorkView(),
            ),
            GoRoute(path: 'reviews', builder: (_, _) => const MyReviewsView()),
            GoRoute(path: 'insights', builder: (_, _) => const InsightsView()),
            GoRoute(
              path: 'tips/:id',
              builder: (_, s) => TipView(int.tryParse(s.id) ?? 1),
            ),
            GoRoute(
              path: 'earn',
              builder: (_, _) => const EarnHubView(),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, s) => EarnDetailsView(s.id),
                  routes: [
                    GoRoute(path: 'add', builder: (_, s) => EarnAddView(s.id)),
                    GoRoute(
                      path: 'record',
                      builder: (_, s) => EarnRecordView(s.id),
                    ),
                    GoRoute(
                      path: 'video',
                      builder: (_, s) => EarnMineView(s.id),
                    ),
                  ],
                ),
              ],
            ),
            ..._shared(Role.creator),
            GoRoute(
              path: 'create',
              pageBuilder: (_, s) =>
                  SheetPage(s.pageKey, const CreatorCreateSheet()),
            ),
            GoRoute(
              path: 'settings/name',
              builder: (_, _) =>
                  const NameView(Role.creator, onLegalName: updateLegalName),
            ),
            GoRoute(
              path: 'settings',
              builder: (_, _) => const CreatorSettingsView(),
            ),
            GoRoute(
              path: 'verification',
              builder: (_, _) => const VerificationView(),
              routes: [
                GoRoute(
                  path: 'edit',
                  builder: (_, _) => const VerifyStepsView(),
                ),
              ],
            ),
            ..._badge(BadgeOffer.of(Role.creator)),
            ..._invite(Role.creator, '/c'),
            GoRoute(
              path: 'socials',
              builder: (_, _) => const SocialAccountsView(),
            ),
          ],
        ),
      ],
    ),
    ShellRoute(
      pageBuilder: (c, s, child) =>
          _fade(c, s, RoleShell(role: Role.brand, child: child)),
      routes: [
        GoRoute(
          path: '/b',
          pageBuilder: (c, s) => _tab(c, s, const BrandHomeView()),
          routes: [
            GoRoute(
              path: 'menu',
              pageBuilder: (_, s) =>
                  _side(s, const Scaffold(body: MenuPanel(role: Role.brand))),
            ),
            GoRoute(
              path: 'campaigns',
              pageBuilder: (c, s) => _tab(
                c,
                s,
                BrandCampaignsView(
                  key: ValueKey(s.uri.query),
                  earn: s.uri.queryParameters['show'] == 'earn',
                ),
              ),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, s) => ManageCampaignView(s.id),
                  routes: [
                    GoRoute(
                      path: 'edit',
                      builder: (_, s) => EditCampaignView(s.id),
                    ),
                    GoRoute(
                      path: 'applications',
                      builder: (_, s) => ApplicationsForBrandView(s.id),
                    ),
                    GoRoute(
                      path: 'fund/:who',
                      builder: (_, s) => FundProjectView(s.id, s.who),
                      routes: [
                        GoRoute(
                          path: 'confirm',
                          builder: (_, s) =>
                              FundConfirmView(s.id, s.who, s.attempt),
                        ),
                        GoRoute(
                          path: 'failed',
                          builder: (_, s) =>
                              FundConfirmView(s.id, s.who, s.attempt),
                        ),
                        GoRoute(
                          path: 'done',
                          builder: (_, s) =>
                              FundDoneView(s.id, s.who, s.network),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: 'public/:id',
              builder: (_, s) => CampaignDetailView(s.id, readOnly: true),
            ),
            GoRoute(
              path: 'post',
              builder: (_, s) => PostCampaignView(
                from: s.uri.queryParameters['from'],
                again: s.uri.queryParameters.containsKey('again'),
              ),
              routes: [
                GoRoute(
                  path: 'sent',
                  builder: (_, s) => PostSentView(
                    s.uri.queryParameters['title'] ?? 'Your campaign',
                  ),
                ),
              ],
            ),
            ..._earn(Role.brand),
            GoRoute(
              path: 'deliverables',
              pageBuilder: (c, s) => _tab(c, s, const BrandDeliverablesView()),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, s) => ReviewWorkView(s.id),
                  routes: [
                    GoRoute(
                      path: 'paid',
                      builder: (_, s) => PayoutReleasedView(s.id),
                    ),
                    GoRoute(
                      path: 'rate',
                      builder: (_, s) => RateCreatorView(s.id),
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(path: 'hired', builder: (_, _) => const HiredView()),
            GoRoute(
              path: 'verification',
              builder: (_, _) => const BusinessView(),
              routes: [
                GoRoute(
                  path: 'edit',
                  builder: (_, _) => const VerifyBusinessView(),
                ),
              ],
            ),
            GoRoute(
              path: 'analytics',
              builder: (_, _) => const AnalyticsView(),
            ),
            GoRoute(
              path: 'billing',
              builder: (_, _) => const BillingView(),
              routes: [
                GoRoute(
                  path: 'wallet',
                  builder: (_, _) => const UnusedMoneyView(Role.brand),
                  routes: [
                    GoRoute(
                      path: 'deposit',
                      builder: (_, _) => const DepositView(Role.brand),
                      routes: [
                        GoRoute(
                          path: 'confirm',
                          builder: (_, s) => DepositConfirmView(
                            Role.brand,
                            s.uri.queryParameters['attempt'],
                          ),
                        ),
                      ],
                    ),
                    GoRoute(
                      path: 'withdraw',
                      builder: (_, _) => const WithdrawUnusedView(Role.brand),
                      routes: [
                        GoRoute(
                          path: 'sent',
                          builder: (_, s) => UnusedSentView(
                            Role.brand,
                            s.uri.queryParameters['id'],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
            GoRoute(
              path: 'payments',
              builder: (_, _) => const BrandPaymentsView(),
            ),
            GoRoute(
              path: 'profile',
              pageBuilder: (c, s) => _tab(c, s, const BrandProfileView()),
              routes: [
                GoRoute(path: 'edit', builder: (_, _) => const EditBrandView()),
              ],
            ),
            GoRoute(
              path: 'create',
              pageBuilder: (_, s) =>
                  SheetPage(s.pageKey, const BrandCreateSheet()),
            ),
            GoRoute(
              path: 'settings/name',
              builder: (_, _) =>
                  const NameView(Role.brand, onLegalName: updateBusinessName),
            ),
            GoRoute(
              path: 'settings',
              builder: (_, _) => const BrandSettingsView(),
            ),
            ..._badge(BadgeOffer.of(Role.brand)),
            ..._invite(Role.brand, '/b'),
            ..._shared(Role.brand),
          ],
        ),
      ],
    ),
    if (BuildConfig.admin)
      ShellRoute(
        pageBuilder: (c, s, child) =>
            _fade(c, s, RoleShell(role: Role.admin, child: child)),
        routes: [
          GoRoute(
            path: '/a',
            pageBuilder: (c, s) => _tab(c, s, const AdminHomeView()),
            routes: [
              GoRoute(
                path: 'menu',
                pageBuilder: (_, s) =>
                    _side(s, const Scaffold(body: MenuPanel(role: Role.admin))),
              ),
              GoRoute(
                path: 'public/:id',
                builder: (_, s) => CampaignDetailView(s.id, readOnly: true),
              ),
              GoRoute(
                path: 'reviews',
                builder: (_, _) => const ChecksView(),
                routes: [
                  GoRoute(path: ':id', builder: (_, s) => CheckView(s.id)),
                ],
              ),
              GoRoute(
                path: 'users',
                builder: (_, _) => const UsersView(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => UserView(s.id),
                    routes: [
                      GoRoute(
                        path: 'public-profile',
                        builder: (_, s) => PersonView(s.id),
                      ),
                      GoRoute(
                        path: 'edit',
                        builder: (_, s) => EditUserView(s.id),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: 'campaigns',
                builder: (_, _) => const AdminCampaignsView(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => CampaignReviewView(s.id),
                  ),
                ],
              ),
              GoRoute(path: 'earn', builder: (_, _) => const AdminEarnView()),
              ..._earn(Role.admin),
              GoRoute(
                path: 'applications',
                builder: (_, _) => const AdminApplicationsView(),
              ),
              GoRoute(
                path: 'deliverables',
                builder: (_, _) => const AdminWorkView(),
              ),
              GoRoute(
                path: 'funds',
                builder: (_, _) => const FundsView(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => FundView(s.id),
                    routes: [
                      GoRoute(
                        path: 'released',
                        builder: (_, s) => FundReleasedView(s.id),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: 'withdrawals',
                builder: (_, _) => const PayoutsView(),
                routes: [
                  GoRoute(
                    path: 'wallet',
                    builder: (_, _) => const UnusedMoneyView(Role.admin),
                    routes: [
                      GoRoute(
                        path: 'deposit',
                        builder: (_, _) => const DepositView(Role.admin),
                        routes: [
                          GoRoute(
                            path: 'confirm',
                            builder: (_, s) => DepositConfirmView(
                              Role.admin,
                              s.uri.queryParameters['attempt'],
                            ),
                          ),
                        ],
                      ),
                      GoRoute(
                        path: 'withdraw',
                        builder: (_, _) => const WithdrawUnusedView(Role.admin),
                        routes: [
                          GoRoute(
                            path: 'sent',
                            builder: (_, s) => UnusedSentView(
                              Role.admin,
                              s.uri.queryParameters['id'],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (_, s) => PayoutView(s.id),
                    routes: [
                      GoRoute(
                        path: 'sent',
                        builder: (_, s) => PayoutSentView(s.id),
                      ),
                    ],
                  ),
                ],
              ),
              GoRoute(
                path: 'transactions',
                builder: (_, _) => PlatformMovesView(),
              ),
              GoRoute(
                path: 'earnings',
                builder: (_, _) => const PlatformEarningsView(),
              ),
              GoRoute(
                path: 'reports',
                builder: (_, _) => const ReportsView(),
                routes: [
                  GoRoute(path: ':id', builder: (_, s) => ReportView(s.id)),
                ],
              ),
              GoRoute(
                path: 'messages',
                builder: (_, _) => const ContactNotesView(),
              ),
              GoRoute(
                path: 'referrals',
                builder: (_, _) => const ReferralsView(),
              ),
              GoRoute(path: 'sources', builder: (_, _) => const SourcesView()),
              GoRoute(
                path: 'analytics',
                builder: (_, _) => const PlatformNumbersView(),
              ),
              GoRoute(
                path: 'insights',
                builder: (_, _) => const SocialNumbersView(),
              ),
              GoRoute(
                path: 'activity',
                builder: (_, _) => const ActivityLogView(),
              ),
              GoRoute(path: 'budgets', builder: (_, _) => const BudgetsView()),
              GoRoute(path: 'friday', builder: (_, _) => const FridayView()),
              GoRoute(path: 'agents', builder: (_, _) => const AgentsView()),
              GoRoute(
                path: 'ai-reports',
                builder: (_, _) => const AiReportsView(),
              ),
              GoRoute(
                path: 'knowledge',
                builder: (_, _) => const KnowledgeView(),
              ),
              GoRoute(path: 'ai-setup', builder: (_, _) => const AiSetupView()),
              GoRoute(
                path: 'leads',
                builder: (_, _) => const LeadsView(),
                routes: [
                  GoRoute(path: ':id', builder: (_, s) => LeadView(s.id)),
                ],
              ),
              GoRoute(
                path: 'email',
                builder: (_, _) => const EmailCentreView(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (_, s) =>
                        NewMailView(to: s.uri.queryParameters['to']),
                  ),
                  GoRoute(path: ':id', builder: (_, s) => MailView(s.id)),
                ],
              ),
              GoRoute(
                path: 'platform',
                builder: (_, _) => const PlatformView(),
                routes: [
                  GoRoute(
                    path: ':name',
                    builder: (_, s) => PlatformPart(s.pathParameters['name']!),
                  ),
                ],
              ),
              GoRoute(
                path: 'provider',
                builder: (_, _) => const ProviderView(),
              ),
              GoRoute(
                path: 'admins',
                builder: (_, _) => const AdminInvitesView(),
              ),
              GoRoute(
                path: 'settings/name',
                builder: (_, _) =>
                    const NameView(Role.admin, onLegalName: updateLegalName),
              ),
              GoRoute(
                path: 'settings',
                builder: (_, _) => const AdminSettingsView(),
              ),
              GoRoute(
                path: 'discover',
                builder: (_, _) => const AdminDiscoverView(),
              ),
              GoRoute(path: 'search', builder: (_, _) => const UsersView()),
              ..._shared(Role.admin),
            ],
          ),
        ],
      ),
  ],
);

/// Create and earn for the side that owns or checks campaigns.
List<RouteBase> _earn(Role role) => [
  GoRoute(
    path: 'earn/new',
    builder: (_, s) => EarnCreateView(
      role,
      from: s.uri.queryParameters['from'],
      again: s.uri.queryParameters.containsKey('again'),
    ),
  ),
  GoRoute(
    path: 'earn/video/:id',
    builder: (_, s) => EarnVideoView(s.id, role),
    routes: [
      GoRoute(
        path: 'analytics',
        builder: (_, s) => EarnAnalyticsView(s.id, role),
      ),
    ],
  ),
  GoRoute(
    path: 'earn/:id',
    builder: (_, s) => EarnCampaignView(
      s.id,
      role,
      key: ValueKey(s.uri.toString()),
      tab: s.number('tab').clamp(0, 2),
    ),
    routes: [
      GoRoute(
        path: 'pay',
        builder: (_, s) => EarnPayView(s.id, role),
        routes: [
          GoRoute(
            path: 'confirm',
            builder: (_, s) => EarnConfirmView(s.id, role, s.attempt),
          ),
        ],
      ),
      if (role == Role.brand)
        GoRoute(path: 'sent', builder: (_, s) => EarnSentView(s.id)),
    ],
  ),
];

List<RouteBase> _badge(BadgeOffer offer) => [
  GoRoute(
    path: 'badge',
    builder: (_, _) => BadgeView(offer),
    routes: [
      GoRoute(path: 'pay', builder: (_, _) => BadgePayView(offer)),
      GoRoute(
        path: 'confirm',
        builder: (_, s) => BadgeConfirmView(offer, s.attempt),
      ),
      GoRoute(
        path: 'failed',
        builder: (_, s) => BadgeConfirmView(offer, s.attempt),
      ),
      GoRoute(path: 'active', builder: (_, _) => BadgeActiveView(offer)),
    ],
  ),
];

List<RouteBase> _invite(Role role, String home) => [
  GoRoute(
    path: 'invite',
    builder: (_, _) => InviteView(role, links: '$home/links'),
  ),
  GoRoute(path: 'links', builder: (_, _) => LinksView(role)),
];

/// Pages every kind of account has under its own address.
List<RouteBase> _shared(Role role) => [
  GoRoute(
    path: 'chats',
    pageBuilder: (c, s) => _tab(c, s, ChatsView(role)),
    routes: [GoRoute(path: ':id', builder: (_, s) => ChatView(role, s.id))],
  ),
  GoRoute(path: 'new-message', builder: (_, _) => NewMessageView(role)),
  GoRoute(path: 'notifications', builder: (_, _) => NoticesView(role)),
  if (role == Role.brand)
    GoRoute(
      path: 'discover',
      pageBuilder: (c, s) => _tab(c, s, const FindCreatorsView()),
    )
  else
    GoRoute(path: 'discover', builder: (_, _) => const DiscoverView()),
  GoRoute(path: 'search', builder: (_, _) => const SearchView()),
  GoRoute(
    path: 'work-full',
    builder: (_, s) => WorkFullView(selection: s.extra as WorkSelection?),
  ),
  GoRoute(path: 'settings/email', builder: (_, _) => const EmailView()),
  GoRoute(path: 'settings/two-step', builder: (_, _) => const TwoStepView()),
  GoRoute(
    path: 'settings/backup-codes',
    builder: (_, s) => BackupCodesView(
      s.extra is List<String> ? s.extra! as List<String> : const [],
    ),
  ),
  GoRoute(path: 'settings/blocked', builder: (_, _) => const BlockedView()),
  GoRoute(path: 'settings/passkeys', builder: (_, _) => const PasskeysView()),
  GoRoute(path: 'settings/apps', builder: (_, _) => const AppsView()),
  GoRoute(path: 'settings/alerts', builder: (_, _) => const AlertsView()),
  GoRoute(
    path: 'settings/appearance',
    builder: (_, _) => const AppearanceView(),
  ),
  GoRoute(
    path: 'settings/delete',
    builder: (_, _) => const DeleteAccountView(),
  ),
];

/// A bottom sheet with its own address, such as the Create sheet.
class SheetPage extends Page<void> {
  const SheetPage(LocalKey key, this.child) : super(key: key);

  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) =>
      SheetRoute((_) => child, settings: this);
}

/// Appears in place, for moments that are not a step deeper into the app.
CustomTransitionPage<void> _fade(
  BuildContext context,
  GoRouterState s,
  Widget child, {
  Duration duration = const Duration(milliseconds: 380),
}) => CustomTransitionPage(
  key: s.pageKey,
  transitionDuration: Motion.of(context, duration),
  reverseTransitionDuration: Motion.of(context, duration),
  transitionsBuilder: (_, a, _, child) => FadeTransition(
    opacity: a.drive(CurveTween(curve: Curves.easeOut)),
    child: child,
  ),
  child: child,
);

/// The menu comes in from the side.
CustomTransitionPage<void> _side(GoRouterState s, Widget child) =>
    CustomTransitionPage(
      key: s.pageKey,
      transitionDuration: Motion.move,
      reverseTransitionDuration: const Duration(milliseconds: 380),
      transitionsBuilder: (context, a, _, child) => Motion.still(context)
          ? FadeTransition(opacity: a, child: child)
          : SlideTransition(
              position: Tween(begin: const Offset(-1, 0), end: Offset.zero)
                  .chain(
                    CurveTween(
                      curve: a.status == AnimationStatus.reverse
                          ? Motion.smooth.flipped
                          : Motion.smooth,
                    ),
                  )
                  .animate(a),
              child: child,
            ),
      child: child,
    );

// Peer destinations dissolve briefly. Only deeper routes use the push gesture.
CustomTransitionPage<void> _tab(
  BuildContext c,
  GoRouterState s,
  Widget child,
) => _fade(c, s, child, duration: const Duration(milliseconds: 180));

extension on GoRouterState {
  String? get attempt => uri.queryParameters['attempt'];
  String get network => uri.queryParameters['network'] ?? 'M-Pesa';
  String get who => pathParameters['who']!;
  String get id => pathParameters['id']!;
  int number(String name) => int.tryParse(uri.queryParameters[name] ?? '') ?? 0;
}

/// Shown for addresses that do not exist, and for pages still being built.
class NotReadyView extends StatelessWidget {
  const NotReadyView({super.key});

  @override
  Widget build(BuildContext context) => KPage(
    title: '',
    onBack: () => goBack(context),
    children: [
      EmptyState(
        photos: const [Photos.coffee, Photos.funkyPhone, Photos.tote],
        title: 'Nothing here yet',
        sub: 'This page isn’t available. Go back and try another one.',
        action: 'Go to home',
        onAction: () => context.go(context.read<Session>().home),
      ),
    ],
  );
}
