/// 全应用统一图标入口：使用微软官方 Fluent System Icons（Regular 20），
/// 替代 `fluent_ui` 自带旧版 `FluentIcons` 字形，保证搜索、排序、筛选等视觉一致。
library;

import 'package:flutter/widgets.dart';
import 'package:fluentui_system_icons/fluentui_system_icons.dart' as fi;

abstract final class V2Icons {
  static const IconData sync = fi.FluentIcons.arrow_sync_20_regular;
  static const IconData cancel = fi.FluentIcons.dismiss_20_regular;
  static const IconData contact = fi.FluentIcons.person_20_regular;
  static const IconData errorBadge = fi.FluentIcons.error_circle_20_regular;
  static const IconData info = fi.FluentIcons.info_20_regular;
  static const IconData add = fi.FluentIcons.add_20_regular;
  static const IconData globe = fi.FluentIcons.globe_20_regular;
  static const IconData comment = fi.FluentIcons.comment_20_regular;
  static const IconData checkMark = fi.FluentIcons.checkmark_20_regular;
  static const IconData folder = fi.FluentIcons.folder_20_regular;
  static const IconData filter = fi.FluentIcons.filter_20_regular;
  static const IconData back = fi.FluentIcons.arrow_left_20_regular;
  static const IconData link = fi.FluentIcons.link_20_regular;
  static const IconData refresh = fi.FluentIcons.arrow_clockwise_20_regular;
  static const IconData cloud = fi.FluentIcons.cloud_20_regular;
  static const IconData search = fi.FluentIcons.search_20_regular;
  static const IconData delete = fi.FluentIcons.delete_20_regular;
  static const IconData readingMode =
      fi.FluentIcons.reading_mode_mobile_20_regular;
  static const IconData lightbulb = fi.FluentIcons.lightbulb_20_regular;
  static const IconData ringer = fi.FluentIcons.alert_20_regular;
  static const IconData settings = fi.FluentIcons.settings_20_regular;
  static const IconData warning = fi.FluentIcons.warning_20_regular;
  static const IconData tag = fi.FluentIcons.tag_20_regular;
  static const IconData wifi = fi.FluentIcons.wifi_1_20_regular;
  static const IconData bookmarks = fi.FluentIcons.bookmark_multiple_20_regular;
  static const IconData download = fi.FluentIcons.arrow_download_20_regular;
  static const IconData document = fi.FluentIcons.document_20_regular;
  static const IconData copy = fi.FluentIcons.copy_20_regular;
  static const IconData inbox = fi.FluentIcons.mail_inbox_20_regular;
  static const IconData clock = fi.FluentIcons.clock_20_regular;
  static const IconData chevronRight = fi.FluentIcons.chevron_right_20_regular;
  static const IconData help = fi.FluentIcons.question_circle_20_regular;
  static const IconData upload = fi.FluentIcons.arrow_upload_20_regular;
  static const IconData up = fi.FluentIcons.arrow_up_20_regular;
  static const IconData syncError =
      fi.FluentIcons.arrow_sync_dismiss_20_regular;
  static const IconData chevronDown = fi.FluentIcons.chevron_down_20_regular;
  static const IconData storage = fi.FluentIcons.storage_20_regular;
  static const IconData sort = fi.FluentIcons.arrow_sort_20_regular;
  static const IconData signOut = fi.FluentIcons.sign_out_20_regular;
  static const IconData shield = fi.FluentIcons.shield_20_regular;
  static const IconData color = fi.FluentIcons.color_20_regular;
  static const IconData photo = fi.FluentIcons.image_20_regular;
  static const IconData palette = fi.FluentIcons.paint_brush_20_regular;
  static const IconData imageCopy = fi.FluentIcons.image_copy_20_regular;
  static const IconData photoError = fi.FluentIcons.image_off_20_regular;
  static const IconData open = fi.FluentIcons.open_20_regular;
  static const IconData moreVertical = fi.FluentIcons.more_vertical_20_regular;
  static const IconData more = fi.FluentIcons.more_horizontal_20_regular;
  static const IconData localeLanguage =
      fi.FluentIcons.local_language_20_regular;
  static const IconData edit = fi.FluentIcons.edit_20_regular;
  static const IconData repeatAll = fi.FluentIcons.arrow_repeat_all_20_regular;
  static const IconData like = fi.FluentIcons.thumb_like_20_regular;
}
