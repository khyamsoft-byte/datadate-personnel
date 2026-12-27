import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'widgets.dart';

/// صفحه اشتراک SaaS: سه پلن، دوره آزمایشی و انتخاب پلن (ذخیره محلی).
class SubscriptionPage extends StatelessWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();

    return BizScaffold(
      title: 'اشتراک',
      body: !provider.loaded
          ? const BizSkeletonList(count: 3)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                BizHero(
                  title: 'پلن فعلی: ${provider.plan.label}',
                  subtitle: provider.isTrialActive
                      ? 'دوره آزمایشی فعال است؛ ${FaNum.ofInt(provider.trialDaysLeft)} روز مانده.'
                      : 'برای امکانات هوش مصنوعی و گزارش پیشرفته، پلن حرفه‌ای را فعال کنید.',
                  trailing: const Biz3dIcon('subscription', size: 88),
                  child: Row(
                    children: [
                      const Biz3dIcon('license', size: 72),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          provider.trialStartedAt == null
                              ? '۱۴ روز همه امکانات حرفه‌ای را رایگان امتحان کنید؛ بدون نیاز به پرداخت.'
                              : provider.isTrialActive
                              ? 'در دوره آزمایشی، دستیار هوش مصنوعی و گزارش‌ها باز است.'
                              : 'دوره آزمایشی تمام شده است؛ برای ادامه، یک پلن انتخاب کنید.',
                          style: vazir(
                            12.5,
                            Colors.white.withValues(alpha: .8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (provider.trialStartedAt == null) ...[
                  const SizedBox(height: 14),
                  BizButton(
                    label: 'شروع دوره آزمایشی ۱۴ روزه',
                    icon: HugeIcons.strokeRoundedSparkles,
                    expand: true,
                    onPressed: () async {
                      await provider.startTrial();
                      if (context.mounted) {
                        showBizSnack(
                          context,
                          'دوره آزمایشی شروع شد؛ امکانات حرفه‌ای باز شد.',
                        );
                      }
                    },
                  ),
                ],
                const SectionTitle('پلن‌ها'),
                for (final plan in SubscriptionPlan.values) ...[
                  _planCard(context, provider, plan),
                  const SizedBox(height: 12),
                ],
                Text(
                  'انتخاب پلن در این نسخه روی دستگاه ذخیره می‌شود؛ پرداخت آنلاین در نسخه بعدی فعال می‌شود.',
                  style: vazir(12, pal.textMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
    );
  }

  Widget _planCard(
    BuildContext context,
    BusinessSuiteProvider provider,
    SubscriptionPlan plan,
  ) {
    final pal = context.pal;
    final selected = provider.plan == plan;
    final popular = plan == SubscriptionPlan.pro;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: selected ? BizColors.black : pal.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: selected ? BizColors.lime : pal.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              HugeIcon(
                icon: plan == SubscriptionPlan.enterprise
                    ? HugeIcons.strokeRoundedCrown
                    : HugeIcons.strokeRoundedSparkles,
                color: selected ? BizColors.lime : BizColors.limeDeep,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  plan.label,
                  style: lalezar(21, selected ? Colors.white : pal.textPrimary),
                ),
              ),
              if (popular)
                const BizChip(
                  label: 'پیشنهاد ما',
                  color: BizColors.lime,
                  selected: true,
                ),
              if (selected) ...[
                const SizedBox(width: 6),
                const BizChip(
                  label: 'فعال',
                  color: BizColors.lime,
                  selected: true,
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            plan.monthlyPrice == 0
                ? 'رایگان'
                : '${Fmt.money(plan.monthlyPrice)} / ماه',
            style: lalezar(19, selected ? BizColors.lime : BizColors.limeDeep),
          ),
          const SizedBox(height: 10),
          for (final feature in plan.features)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                    color: selected ? BizColors.lime : pal.success,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      feature,
                      style: vazir(
                        13,
                        selected
                            ? Colors.white.withValues(alpha: .9)
                            : pal.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
          BizButton(
            label: selected ? 'پلن فعلی شما' : 'انتخاب پلن ${plan.label}',
            icon: HugeIcons.strokeRoundedTick02,
            dark: !selected,
            expand: true,
            onPressed: selected
                ? null
                : () async {
                    await provider.setPlan(plan);
                    if (context.mounted) {
                      showBizSnack(context, 'پلن ${plan.label} فعال شد.');
                    }
                  },
          ),
        ],
      ),
    );
  }
}
