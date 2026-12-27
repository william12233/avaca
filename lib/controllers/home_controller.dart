import 'package:flutter/material.dart';
import '../core/database.dart';
import '../models/global_search.dart';

final class HomeSearchState {
  const HomeSearchState({
    required this.isOpen,
    required this.searchValue,
    required this.refreshGallery,
  });

  final bool isOpen;
  final String searchValue;
  final bool refreshGallery;
}

/// 管理首頁的搜尋、篩選、排序與頁面導向狀態。
class HomeController {
  HomeController({required this.db});

  final AppDatabase db;

  String currentSearch = '';
  String currentFilter = 'all';
  String currentSort = 'created_desc';
  bool isSearchOpen = false;

  /// 取得首頁可用的篩選選項。
  List<String> getFilterOptions() {
    return ['all', 'censored', 'uncensored', 'western', 'fc2', 'domestic'];
  }

  /// 取得首頁可用的排序選項。
  List<String> getSortOptions() {
    return [
      'created_desc',
      'created_asc',
      'modified_desc',
      'modified_asc',
      'age_asc',
      'age_desc',
      'rating_face_desc',
      'rating_chest_desc',
      'rating_body_desc',
      'rating_charm_desc',
      'rating_average_desc',
    ];
  }

  /// 切換搜尋列顯示狀態。
  ///
  /// 關閉搜尋列時會清空目前搜尋文字，並通知外部重新整理列表。
  HomeSearchState toggleSearch() {
    isSearchOpen = !isSearchOpen;
    var refreshGallery = false;

    if (!isSearchOpen) {
      currentSearch = '';
      refreshGallery = true;
    }

    return HomeSearchState(
      isOpen: isSearchOpen,
      searchValue: currentSearch,
      refreshGallery: refreshGallery,
    );
  }

  /// 更新目前搜尋文字。
  void changeSearch(String? searchValue) {
    currentSearch = searchValue ?? '';
  }

  /// 更新目前篩選條件。
  void selectFilter(String filterValue) {
    currentFilter = filterValue;
  }

  /// 更新目前排序條件。
  void changeSort(String sortValue) {
    currentSort = sortValue;
  }

  /// 使用目前篩選與排序狀態取得首頁列表資料。
  ///
  /// 搜尋文字不影響畫廊：輸入非空時首頁改顯示全域搜尋結果，
  /// 清空後回到原本的篩選／排序瀏覽。
  Future<List<Map<String, Object?>>> getGalleryData() {
    return db.getAllActresses(
      filterType: _filterValueForDatabase(currentFilter),
      sortBy: _sortValueForDatabase(currentSort),
    );
  }

  /// 全域搜尋女優與作品，結果分組並附總數。
  Future<GlobalSearchResults> searchCollection(String query) {
    return db.searchCollection(query);
  }

  String _filterValueForDatabase(String filterValue) {
    return switch (filterValue) {
      'all' => '全部',
      'censored' => '有碼',
      'uncensored' => '無碼',
      'western' => '歐美',
      'fc2' => 'FC2',
      'domestic' => '國產',
      _ => filterValue,
    };
  }

  String _sortValueForDatabase(String sortValue) {
    return switch (sortValue) {
      'created_desc' => '新增時間 (新到舊)',
      'created_asc' => '新增時間 (舊到新)',
      'modified_desc' => '修改時間 (新到舊)',
      'modified_asc' => '修改時間 (舊到新)',
      'name_asc' => '名稱 (A-Z)',
      'name_desc' => '名稱 (Z-A)',
      'age_asc' => '年齡 (低到高)',
      'age_desc' => '年齡 (高到低)',
      _ => sortValue,
    };
  }

  /// 前往詳細頁。
  Future<void> goDetail(BuildContext context, int actressId) async {
    await Navigator.of(context).pushNamed('/detail/$actressId');
  }

  /// 前往設定頁。
  Future<void> goSettings(BuildContext context) async {
    await Navigator.of(context).pushNamed('/settings');
  }

  /// 前往新增頁。
  Future<void> goAdd(BuildContext context) async {
    await Navigator.of(context).pushNamed('/add');
  }
}
