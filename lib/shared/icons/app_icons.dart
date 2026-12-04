import 'package:font_awesome_flutter/font_awesome_flutter.dart';

/// Centralized Font Awesome icon registry for the entire application.
///
/// Primary navigation items provide separate regular (inactive) and solid
/// (active) variants so active state is visually distinct.
abstract final class AppIcons {
  // Primary navigation (inactive = regular, active = solid)
  static const FaIconData navHome = FontAwesomeIcons.house;
  static const FaIconData navHomeActive = FontAwesomeIcons.solidHouse;

  static const FaIconData navAttendance = FontAwesomeIcons.camera;
  static const FaIconData navAttendanceActive = FontAwesomeIcons.solidCamera;

  static const FaIconData navProfile = FontAwesomeIcons.user;
  static const FaIconData navProfileActive = FontAwesomeIcons.solidUser;

  // Secondary / workspace routes
  static const FaIconData scheduleDetail = FontAwesomeIcons.calendarDays;
  static const FaIconData checkIn = FontAwesomeIcons.camera;
  static const FaIconData previewDetail = FontAwesomeIcons.fileLines;
  static const FaIconData responsivePreview =
      FontAwesomeIcons.tabletScreenButton;
  static const FaIconData adminWorkspace = FontAwesomeIcons.userGear;
  static const FaIconData ownerWorkspace = FontAwesomeIcons.award;
  static const FaIconData cashierWorkspace = FontAwesomeIcons.cashRegister;

  // Common UI & Employee workspace icons
  static const FaIconData back = FontAwesomeIcons.arrowLeft;
  static const FaIconData clock = FontAwesomeIcons.clock;
  static const FaIconData userClock = FontAwesomeIcons.userClock;
  static const FaIconData calendarDay = FontAwesomeIcons.calendarDay;
  static const FaIconData calendarCheck = FontAwesomeIcons.calendarCheck;
  static const FaIconData clipboardCheck = FontAwesomeIcons.clipboardCheck;
  static const FaIconData idCard = FontAwesomeIcons.idCard;
  static const FaIconData logout = FontAwesomeIcons.rightFromBracket;
  static const FaIconData briefcase = FontAwesomeIcons.briefcase;
  static const FaIconData info = FontAwesomeIcons.circleInfo;
  static const FaIconData externalLink =
      FontAwesomeIcons.arrowUpRightFromSquare;
  static const FaIconData circleCheck = FontAwesomeIcons.circleCheck;
  static const FaIconData solidCircleCheck = FontAwesomeIcons.solidCircleCheck;
  static const FaIconData warning = FontAwesomeIcons.triangleExclamation;
  static const FaIconData locationOff = FontAwesomeIcons.locationDot;
  static const FaIconData imagePreview = FontAwesomeIcons.image;
  static const FaIconData chevronRight = FontAwesomeIcons.chevronRight;
  static const FaIconData history = FontAwesomeIcons.clockRotateLeft;

  // Cashier workspace icons
  static const FaIconData store = FontAwesomeIcons.store;
  static const FaIconData key = FontAwesomeIcons.key;
  static const FaIconData shieldHalved = FontAwesomeIcons.shieldHalved;
  static const FaIconData receipt = FontAwesomeIcons.receipt;
  static const FaIconData mugHot = FontAwesomeIcons.mugHot;
  static const FaIconData deleteLeft = FontAwesomeIcons.deleteLeft;
  static const FaIconData powerOff = FontAwesomeIcons.powerOff;
  static const FaIconData refresh = FontAwesomeIcons.arrowsRotate;
  static const FaIconData play = FontAwesomeIcons.play;
  static const FaIconData stop = FontAwesomeIcons.stop;
  static const FaIconData search = FontAwesomeIcons.magnifyingGlass;
  static const FaIconData plus = FontAwesomeIcons.plus;
  static const FaIconData minus = FontAwesomeIcons.minus;
  static const FaIconData trash = FontAwesomeIcons.trashCan;
  static const FaIconData cart = FontAwesomeIcons.bagShopping;
  static const FaIconData qris = FontAwesomeIcons.qrcode;
  static const FaIconData cash = FontAwesomeIcons.moneyBillWave;
  static const FaIconData printer = FontAwesomeIcons.print;
  static const FaIconData bluetooth = FontAwesomeIcons.bluetoothB;
}
