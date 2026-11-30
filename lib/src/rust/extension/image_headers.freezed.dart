// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'image_headers.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$HeaderError {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderError);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'HeaderError()';
}


}

/// @nodoc
class $HeaderErrorCopyWith<$Res>  {
$HeaderErrorCopyWith(HeaderError _, $Res Function(HeaderError) __);
}


/// Adds pattern-matching-related methods to [HeaderError].
extension HeaderErrorPatterns on HeaderError {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( HeaderError_NoHosts value)?  noHosts,TResult Function( HeaderError_InvalidHost value)?  invalidHost,TResult Function( HeaderError_ForbiddenHeader value)?  forbiddenHeader,TResult Function( HeaderError_InvalidHeaderName value)?  invalidHeaderName,TResult Function( HeaderError_InvalidHeaderValue value)?  invalidHeaderValue,TResult Function( HeaderError_DuplicateHeader value)?  duplicateHeader,required TResult orElse(),}){
final _that = this;
switch (_that) {
case HeaderError_NoHosts() when noHosts != null:
return noHosts(_that);case HeaderError_InvalidHost() when invalidHost != null:
return invalidHost(_that);case HeaderError_ForbiddenHeader() when forbiddenHeader != null:
return forbiddenHeader(_that);case HeaderError_InvalidHeaderName() when invalidHeaderName != null:
return invalidHeaderName(_that);case HeaderError_InvalidHeaderValue() when invalidHeaderValue != null:
return invalidHeaderValue(_that);case HeaderError_DuplicateHeader() when duplicateHeader != null:
return duplicateHeader(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( HeaderError_NoHosts value)  noHosts,required TResult Function( HeaderError_InvalidHost value)  invalidHost,required TResult Function( HeaderError_ForbiddenHeader value)  forbiddenHeader,required TResult Function( HeaderError_InvalidHeaderName value)  invalidHeaderName,required TResult Function( HeaderError_InvalidHeaderValue value)  invalidHeaderValue,required TResult Function( HeaderError_DuplicateHeader value)  duplicateHeader,}){
final _that = this;
switch (_that) {
case HeaderError_NoHosts():
return noHosts(_that);case HeaderError_InvalidHost():
return invalidHost(_that);case HeaderError_ForbiddenHeader():
return forbiddenHeader(_that);case HeaderError_InvalidHeaderName():
return invalidHeaderName(_that);case HeaderError_InvalidHeaderValue():
return invalidHeaderValue(_that);case HeaderError_DuplicateHeader():
return duplicateHeader(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( HeaderError_NoHosts value)?  noHosts,TResult? Function( HeaderError_InvalidHost value)?  invalidHost,TResult? Function( HeaderError_ForbiddenHeader value)?  forbiddenHeader,TResult? Function( HeaderError_InvalidHeaderName value)?  invalidHeaderName,TResult? Function( HeaderError_InvalidHeaderValue value)?  invalidHeaderValue,TResult? Function( HeaderError_DuplicateHeader value)?  duplicateHeader,}){
final _that = this;
switch (_that) {
case HeaderError_NoHosts() when noHosts != null:
return noHosts(_that);case HeaderError_InvalidHost() when invalidHost != null:
return invalidHost(_that);case HeaderError_ForbiddenHeader() when forbiddenHeader != null:
return forbiddenHeader(_that);case HeaderError_InvalidHeaderName() when invalidHeaderName != null:
return invalidHeaderName(_that);case HeaderError_InvalidHeaderValue() when invalidHeaderValue != null:
return invalidHeaderValue(_that);case HeaderError_DuplicateHeader() when duplicateHeader != null:
return duplicateHeader(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  noHosts,TResult Function( String field0)?  invalidHost,TResult Function( String field0)?  forbiddenHeader,TResult Function( String field0)?  invalidHeaderName,TResult Function( String field0)?  invalidHeaderValue,TResult Function( String field0)?  duplicateHeader,required TResult orElse(),}) {final _that = this;
switch (_that) {
case HeaderError_NoHosts() when noHosts != null:
return noHosts();case HeaderError_InvalidHost() when invalidHost != null:
return invalidHost(_that.field0);case HeaderError_ForbiddenHeader() when forbiddenHeader != null:
return forbiddenHeader(_that.field0);case HeaderError_InvalidHeaderName() when invalidHeaderName != null:
return invalidHeaderName(_that.field0);case HeaderError_InvalidHeaderValue() when invalidHeaderValue != null:
return invalidHeaderValue(_that.field0);case HeaderError_DuplicateHeader() when duplicateHeader != null:
return duplicateHeader(_that.field0);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  noHosts,required TResult Function( String field0)  invalidHost,required TResult Function( String field0)  forbiddenHeader,required TResult Function( String field0)  invalidHeaderName,required TResult Function( String field0)  invalidHeaderValue,required TResult Function( String field0)  duplicateHeader,}) {final _that = this;
switch (_that) {
case HeaderError_NoHosts():
return noHosts();case HeaderError_InvalidHost():
return invalidHost(_that.field0);case HeaderError_ForbiddenHeader():
return forbiddenHeader(_that.field0);case HeaderError_InvalidHeaderName():
return invalidHeaderName(_that.field0);case HeaderError_InvalidHeaderValue():
return invalidHeaderValue(_that.field0);case HeaderError_DuplicateHeader():
return duplicateHeader(_that.field0);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  noHosts,TResult? Function( String field0)?  invalidHost,TResult? Function( String field0)?  forbiddenHeader,TResult? Function( String field0)?  invalidHeaderName,TResult? Function( String field0)?  invalidHeaderValue,TResult? Function( String field0)?  duplicateHeader,}) {final _that = this;
switch (_that) {
case HeaderError_NoHosts() when noHosts != null:
return noHosts();case HeaderError_InvalidHost() when invalidHost != null:
return invalidHost(_that.field0);case HeaderError_ForbiddenHeader() when forbiddenHeader != null:
return forbiddenHeader(_that.field0);case HeaderError_InvalidHeaderName() when invalidHeaderName != null:
return invalidHeaderName(_that.field0);case HeaderError_InvalidHeaderValue() when invalidHeaderValue != null:
return invalidHeaderValue(_that.field0);case HeaderError_DuplicateHeader() when duplicateHeader != null:
return duplicateHeader(_that.field0);case _:
  return null;

}
}

}

/// @nodoc


class HeaderError_NoHosts extends HeaderError {
  const HeaderError_NoHosts(): super._();
  






@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderError_NoHosts);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'HeaderError.noHosts()';
}


}




/// @nodoc


class HeaderError_InvalidHost extends HeaderError {
  const HeaderError_InvalidHost(this.field0): super._();
  

 final  String field0;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderError_InvalidHostCopyWith<HeaderError_InvalidHost> get copyWith => _$HeaderError_InvalidHostCopyWithImpl<HeaderError_InvalidHost>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderError_InvalidHost&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'HeaderError.invalidHost(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $HeaderError_InvalidHostCopyWith<$Res> implements $HeaderErrorCopyWith<$Res> {
  factory $HeaderError_InvalidHostCopyWith(HeaderError_InvalidHost value, $Res Function(HeaderError_InvalidHost) _then) = _$HeaderError_InvalidHostCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$HeaderError_InvalidHostCopyWithImpl<$Res>
    implements $HeaderError_InvalidHostCopyWith<$Res> {
  _$HeaderError_InvalidHostCopyWithImpl(this._self, this._then);

  final HeaderError_InvalidHost _self;
  final $Res Function(HeaderError_InvalidHost) _then;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(HeaderError_InvalidHost(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HeaderError_ForbiddenHeader extends HeaderError {
  const HeaderError_ForbiddenHeader(this.field0): super._();
  

 final  String field0;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderError_ForbiddenHeaderCopyWith<HeaderError_ForbiddenHeader> get copyWith => _$HeaderError_ForbiddenHeaderCopyWithImpl<HeaderError_ForbiddenHeader>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderError_ForbiddenHeader&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'HeaderError.forbiddenHeader(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $HeaderError_ForbiddenHeaderCopyWith<$Res> implements $HeaderErrorCopyWith<$Res> {
  factory $HeaderError_ForbiddenHeaderCopyWith(HeaderError_ForbiddenHeader value, $Res Function(HeaderError_ForbiddenHeader) _then) = _$HeaderError_ForbiddenHeaderCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$HeaderError_ForbiddenHeaderCopyWithImpl<$Res>
    implements $HeaderError_ForbiddenHeaderCopyWith<$Res> {
  _$HeaderError_ForbiddenHeaderCopyWithImpl(this._self, this._then);

  final HeaderError_ForbiddenHeader _self;
  final $Res Function(HeaderError_ForbiddenHeader) _then;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(HeaderError_ForbiddenHeader(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HeaderError_InvalidHeaderName extends HeaderError {
  const HeaderError_InvalidHeaderName(this.field0): super._();
  

 final  String field0;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderError_InvalidHeaderNameCopyWith<HeaderError_InvalidHeaderName> get copyWith => _$HeaderError_InvalidHeaderNameCopyWithImpl<HeaderError_InvalidHeaderName>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderError_InvalidHeaderName&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'HeaderError.invalidHeaderName(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $HeaderError_InvalidHeaderNameCopyWith<$Res> implements $HeaderErrorCopyWith<$Res> {
  factory $HeaderError_InvalidHeaderNameCopyWith(HeaderError_InvalidHeaderName value, $Res Function(HeaderError_InvalidHeaderName) _then) = _$HeaderError_InvalidHeaderNameCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$HeaderError_InvalidHeaderNameCopyWithImpl<$Res>
    implements $HeaderError_InvalidHeaderNameCopyWith<$Res> {
  _$HeaderError_InvalidHeaderNameCopyWithImpl(this._self, this._then);

  final HeaderError_InvalidHeaderName _self;
  final $Res Function(HeaderError_InvalidHeaderName) _then;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(HeaderError_InvalidHeaderName(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HeaderError_InvalidHeaderValue extends HeaderError {
  const HeaderError_InvalidHeaderValue(this.field0): super._();
  

 final  String field0;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderError_InvalidHeaderValueCopyWith<HeaderError_InvalidHeaderValue> get copyWith => _$HeaderError_InvalidHeaderValueCopyWithImpl<HeaderError_InvalidHeaderValue>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderError_InvalidHeaderValue&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'HeaderError.invalidHeaderValue(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $HeaderError_InvalidHeaderValueCopyWith<$Res> implements $HeaderErrorCopyWith<$Res> {
  factory $HeaderError_InvalidHeaderValueCopyWith(HeaderError_InvalidHeaderValue value, $Res Function(HeaderError_InvalidHeaderValue) _then) = _$HeaderError_InvalidHeaderValueCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$HeaderError_InvalidHeaderValueCopyWithImpl<$Res>
    implements $HeaderError_InvalidHeaderValueCopyWith<$Res> {
  _$HeaderError_InvalidHeaderValueCopyWithImpl(this._self, this._then);

  final HeaderError_InvalidHeaderValue _self;
  final $Res Function(HeaderError_InvalidHeaderValue) _then;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(HeaderError_InvalidHeaderValue(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class HeaderError_DuplicateHeader extends HeaderError {
  const HeaderError_DuplicateHeader(this.field0): super._();
  

 final  String field0;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$HeaderError_DuplicateHeaderCopyWith<HeaderError_DuplicateHeader> get copyWith => _$HeaderError_DuplicateHeaderCopyWithImpl<HeaderError_DuplicateHeader>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is HeaderError_DuplicateHeader&&(identical(other.field0, field0) || other.field0 == field0));
}


@override
int get hashCode {
    return Object.hash(runtimeType,field0);
}

@override
String toString() {
    return 'HeaderError.duplicateHeader(field0: $field0)';
}


}

/// @nodoc
abstract mixin class $HeaderError_DuplicateHeaderCopyWith<$Res> implements $HeaderErrorCopyWith<$Res> {
  factory $HeaderError_DuplicateHeaderCopyWith(HeaderError_DuplicateHeader value, $Res Function(HeaderError_DuplicateHeader) _then) = _$HeaderError_DuplicateHeaderCopyWithImpl;
@useResult
$Res call({
 String field0
});




}
/// @nodoc
class _$HeaderError_DuplicateHeaderCopyWithImpl<$Res>
    implements $HeaderError_DuplicateHeaderCopyWith<$Res> {
  _$HeaderError_DuplicateHeaderCopyWithImpl(this._self, this._then);

  final HeaderError_DuplicateHeader _self;
  final $Res Function(HeaderError_DuplicateHeader) _then;

/// Create a copy of HeaderError
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? field0 = null,}) {
  return _then(HeaderError_DuplicateHeader(
null == field0 ? _self.field0 : field0 // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
