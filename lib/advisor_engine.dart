import 'finance_models.dart';
import 'finance_store.dart';

class AdvisorEngine {
  const AdvisorEngine(this.store);

  final FinanceStore store;

  String reply(String question) {
    final text = question.trim().toLowerCase();
    if (text.isEmpty) return 'Асуултаа бичээрэй.';

    if (_has(text, ['зорилго', 'хуримтлал', 'хадгал', 'goal'])) {
      if (store.goals.isEmpty) {
        return 'Одоогоор хуримтлалын зорилго алга. Зорилго хэсгээс шинэ зорилго үүсгэж болно.';
      }
      final goals = [
        ...store.goals,
      ]..sort((a, b) => (b.isPriority ? 1 : 0).compareTo(a.isPriority ? 1 : 0));
      final goal = goals.first;
      return '“${goal.title}” зорилгод ${formatMoney(goal.remaining)} дутуу байна. '
          'Сар бүр ойролцоогоор ${formatMoney(goal.monthlyNeeded())} хуримтлуулбал төлөвлөгөөндөө хүрнэ.';
    }

    if (_has(text, ['орлого', 'цалин', 'income'])) {
      return 'Бүртгэсэн нийт орлого ${formatMoney(store.income)} байна. '
          'Орлогоосоо тогтмол дүнг хуримтлалд хуваарилахыг зөвлөе.';
    }

    if (_has(text, [
      'зарлага',
      'зардал',
      'юунд',
      'ангилал',
      'expense',
      'хэмн',
    ])) {
      final categories = store.expenseCategories.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      if (categories.isEmpty) {
        return 'Зарлага бүртгээгүй байна. Гүйлгээ нэмбэл зарлагын шинжилгээ гаргаж өгнө.';
      }
      final top = categories.first;
      final share = store.expenses == 0
          ? 0
          : (top.value * 100 / store.expenses).round();
      return 'Бүртгэсэн нийт зарлага ${formatMoney(store.expenses)}. '
          'Хамгийн их нь “${top.key}” ангилалд ${formatMoney(top.value)} ($share%) байна. '
          'Энэ ангиллын зардлыг бага багаар бууруулж үзээрэй.';
    }

    if (_has(text, ['үлдэгдэл', 'баланс', 'тэнцэл', 'balance', 'мөнгө'])) {
      return 'Бүртгэсэн орлого ${formatMoney(store.income)}, зарлага ${formatMoney(store.expenses)}. '
          'Зөрүү нь ${formatMoney(store.balance)} байна.';
    }

    return 'Би бүртгэсэн санхүүгийн мэдээлэлд тулгуурлан хариулна. '
        '“Миний зарлага хэд вэ?”, “Үлдэгдэл хэд вэ?”, “Зорилгодоо сар бүр хэдийг хуримтлуулах вэ?” гэж асуугаарай.';
  }

  bool _has(String text, List<String> words) =>
      words.any((word) => text.contains(word));
}
