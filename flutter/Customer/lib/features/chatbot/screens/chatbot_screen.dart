import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/routes/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../controllers/chatbot_controller.dart';
import '../models/chatbot_model.dart';

const Color _brandOrange = Color(0xFFFF6600);
const Color _pageBackground = Color(0xFFFAFAFC);
const Color _cardColor = Colors.white;
const Color _mainText = Color(0xFF181A20);
const Color _secondaryText = Color(0xFF6E7485);
const Color _softOrange = Color(0xFFFF6600);
const Color _borderColor = Color(0xFFECEEF2);

class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key, this.controller});

  final ChatbotController? controller;

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  late final ChatbotController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();

    _controller = widget.controller ?? ChatbotController();
    _ownsController = widget.controller == null;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.load();
    });
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: _pageBackground,
          appBar: _buildAppBar(),
          body: _buildBody(context),
        );
      },
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _cardColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      automaticallyImplyLeading: true,
      titleSpacing: 4,
      leading: IconButton(
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 19, color: Color(0xFF111111)),
      ),
      title: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _softOrange.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: _brandOrange,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppLocalizations.translate('مساعد AurexSafe'),
                  style: const TextStyle(
                    color: _mainText,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      AppLocalizations.translate('مساعدك الذكي'),
                      style: const TextStyle(
                        color: _secondaryText,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        fontFamily: 'Poppins',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_controller.isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: _brandOrange,
          strokeWidth: 2.5,
        ),
      );
    }

    return Directionality(
      textDirection: Directionality.of(context),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              children: [
                _welcome(),
                _quickActions(),
                ..._controller.messages.map(
                  (message) => _BotBubble(message: message),
                ),
                if (_controller.cards.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _Cards(
                    type: _controller.cardType ?? 'product',
                    cards: _controller.cards,
                    onTap: _openCard,
                  ),
                ],
                if (_controller.handoff) ...[
                  const SizedBox(height: 14),
                  _HandoffCard(
                    onComplaint: () {
                      Navigator.of(context).pushNamed(
                        AppRoutes.complaint,
                      );
                    },
                  ),
                ],
                if (_controller.errorMessage != null) ...[
                  const SizedBox(height: 12),
                  _ErrorMessage(
                    message: _controller.errorMessage!,
                    onRetry: _controller.isSending ? null : _controller.retryLast,
                  ),
                ],
              ],
            ),
          ),
          _Composer(controller: _controller),
        ],
      ),
    );
  }

  Widget _welcome() {
    return _BotBubble(
      message: ChatbotMessageModel(
        id: 0,
        sender: 'bot',
        body: AppLocalizations.translate(
          'مرحبًا بك في مساعد AurexSafe. كيف أستطيع مساعدتك اليوم؟',
        ),
        messageType: 'text',
        referenceType: null,
        referenceId: null,
        createdAt: null,
      ),
    );
  }

  Widget _quickActions() {
    final actions = [
      _QuickActionData(
        icon: Icons.shopping_bag_outlined,
        label: 'البحث عن منتج',
        message: 'أريد البحث عن منتج',
      ),
      _QuickActionData(
        icon: Icons.handyman_outlined,
        label: 'البحث عن خدمة',
        message: 'أريد البحث عن خدمة',
      ),
      _QuickActionData(
        icon: Icons.local_shipping_outlined,
        label: 'متابعة طلب',
        message: 'أريد متابعة طلب',
      ),
      _QuickActionData(
        icon: Icons.help_outline_rounded,
        label: 'الأسئلة الشائعة',
        message: 'كيف أستعيد كلمة المرور؟',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 18, top: 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: actions.map((action) {
          return InkWell(
            onTap: _controller.isSending ? null : () => _controller.send(action.message),
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: _cardColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _borderColor),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.02),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    action.icon,
                    size: 16,
                    color: _brandOrange,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    AppLocalizations.translate(action.label),
                    style: const TextStyle(
                      color: _mainText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'Poppins',
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _openCard(ChatbotCardModel card) {
    Navigator.of(context).pushNamed(
      card.type == 'service' ? AppRoutes.serviceDetails : AppRoutes.productDetails,
      arguments: card.id,
    );
  }
}

class _QuickActionData {
  const _QuickActionData({
    required this.icon,
    required this.label,
    required this.message,
  });

  final IconData icon;
  final String label;
  final String message;
}

class _BotBubble extends StatelessWidget {
  const _BotBubble({required this.message});

  final ChatbotMessageModel message;

  @override
  Widget build(BuildContext context) {
    final customer = message.isCustomer;

    return Align(
      alignment: customer ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: customer ? _brandOrange : _cardColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(customer ? 16 : 4),
            bottomRight: Radius.circular(customer ? 4 : 16),
          ),
          border: customer ? null : Border.all(color: _borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          message.body,
          style: TextStyle(
            color: customer ? Colors.white : _mainText,
            fontSize: 13,
            height: 1.5,
            fontWeight: FontWeight.w500,
            fontFamily: 'Poppins',
          ),
        ),
      ),
    );
  }
}

class _Cards extends StatelessWidget {
  const _Cards({
    required this.type,
    required this.cards,
    required this.onTap,
  });

  final String type;
  final List<ChatbotCardModel> cards;
  final ValueChanged<ChatbotCardModel> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 235,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final card = cards[index];

          return SizedBox(
            width: 165,
            child: Material(
              color: _cardColor,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onTap(card),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: _borderColor),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: card.imageUrl == null
                                  ? _imagePlaceholder()
                                  : Image.network(
                                      card.imageUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => _imagePlaceholder(),
                                    ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: _brandOrange,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  type == 'service' ? Icons.handyman_outlined : Icons.shopping_bag_outlined,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              card.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _mainText,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Poppins',
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${card.price.toStringAsFixed(2)} ${card.currency}',
                              style: const TextStyle(
                                color: _brandOrange,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'Poppins',
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    AppLocalizations.translate(
                                      type == 'service' ? 'طلب الخدمة' : 'عرض التفاصيل',
                                    ),
                                    style: const TextStyle(
                                      color: _secondaryText,
                                      fontSize: 10,
                                      fontFamily: 'Poppins',
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 11,
                                  color: _brandOrange,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      color: _pageBackground,
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          color: _brandOrange,
          size: 38,
        ),
      ),
    );
  }
}

class _HandoffCard extends StatelessWidget {
  const _HandoffCard({required this.onComplaint});

  final VoidCallback onComplaint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.support_agent_rounded,
                color: _brandOrange,
                size: 22,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'هل تحتاج إلى مساعدة إضافية؟',
                  style: TextStyle(
                    color: _mainText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'Poppins',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            AppLocalizations.translate(
              'يمكنك تقديم شكوى ليقوم فريق الدعم بمتابعتك.',
            ),
            style: const TextStyle(
              color: _secondaryText,
              fontSize: 12,
              height: 1.5,
              fontFamily: 'Poppins',
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onComplaint,
              style: OutlinedButton.styleFrom(
                foregroundColor: _brandOrange,
                side: const BorderSide(color: _brandOrange, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
              child: Text(
                AppLocalizations.translate('تقديم شكوى'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  fontFamily: 'Poppins',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorMessage extends StatelessWidget {
  const _ErrorMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: Colors.red,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 12,
                fontFamily: 'Poppins',
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: Text(
                AppLocalizations.translate('إعادة المحاولة'),
                style: const TextStyle(
                  color: _brandOrange,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.controller});

  final ChatbotController controller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: _cardColor,
        border: const Border(
          top: BorderSide(color: _borderColor),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller.messageController,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.newline,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 14,
                  color: _mainText,
                ),
                decoration: InputDecoration(
                  hintText: AppLocalizations.translate(
                    'اكتب رسالتك...',
                  ),
                  hintStyle: const TextStyle(
                    color: _secondaryText,
                    fontSize: 13,
                    fontFamily: 'Poppins',
                  ),
                  filled: true,
                  fillColor: _pageBackground,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: _borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: _brandOrange, width: 1.5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: controller.isSending ? null : controller.send,
              icon: Container(
                width: 42,
                height: 42,
                decoration: const BoxDecoration(
                  color: _brandOrange,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: controller.isSending
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(
                          Icons.send_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
