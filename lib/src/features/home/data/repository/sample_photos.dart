// SAMPLE DATA. Photos from Unsplash (https://unsplash.com), hotlinked as its
// API terms require, with each photographer credited where the photo shows.

import 'package:roadway/src/core/entities/photo.dart';

abstract final class SamplePhotos {
  static const Photo cartagena = Photo(
    url: 'https://images.unsplash.com/photo-1714686495394-73e2bb1bbd39?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8M3x8Q2FydGFnZW5hJTIwQ29sb21iaWF8ZW58MXwwfHx8MTc5ODA1MjcxN3ww',
    author: 'Ricky Beron',
    authorUrl: 'https://unsplash.com/@nacio1966?utm_source=roadway&utm_medium=referral',
    placeholderArgb: 0xFFF3F3F3,
  );

  static const Photo villaDeLeyva = Photo(
    url: 'https://images.unsplash.com/photo-1610396774961-7426ecd9346c?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8MXx8VmlsbGElMjBkZSUyMExleXZhfGVufDF8MHx8fDE3OTgwNTI3MTh8MA',
    author: 'Juan Martin Lopez',
    authorUrl: 'https://unsplash.com/@jmlopezrestrepo?utm_source=roadway&utm_medium=referral',
    placeholderArgb: 0xFF738CA6,
  );

  static const Photo guatape = Photo(
    url: 'https://images.unsplash.com/photo-1539617546058-a8f9510b464e?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8MXx8R3VhdGFwZSUyMENvbG9tYmlhfGVufDF8MHx8fDE3OTgwNTI3MTh8MA',
    author: 'Robin Noguier',
    authorUrl: 'https://unsplash.com/@robinnoguier?utm_source=roadway&utm_medium=referral',
    placeholderArgb: 0xFF40A6D9,
  );

  static const Photo salento = Photo(
    url: 'https://images.unsplash.com/photo-1568489711036-9c94a7d5aea6?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8Mnx8U2FsZW50byUyMENvbG9tYmlhfGVufDF8MHx8fDE3OTgwNTI3MTl8MA',
    author: 'Jan Kronies',
    authorUrl: 'https://unsplash.com/@jankronies?utm_source=roadway&utm_medium=referral',
    placeholderArgb: 0xFF262626,
  );

  static const Photo tayrona = Photo(
    url: 'https://images.unsplash.com/photo-1612815867823-85cf0957890b?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8M3x8U2FudGElMjBNYXJ0YSUyMENvbG9tYmlhfGVufDF8MHx8fDE3OTgwNTI3MTl8MA',
    author: 'Azzedine Rouichi',
    authorUrl:
        'https://unsplash.com/@rouichi?utm_source=roadway&utm_medium=referral',
    placeholderArgb: 0xFF0C8CC0,
  );
}
