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

  // More of each destination, for its gallery (the cover comes first).
  static const List<Photo> salentoGallery = <Photo>[
    Photo(
      url: 'https://images.unsplash.com/photo-1693357483341-204143afdeb7?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8NXx8U2FsZW50byUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzB8MA&ixlib=rb-4.1.0',
      author: 'Nicole Arango Lang',
      authorUrl: 'https://unsplash.com/@nicolearangolang?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9D9D9,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1714924734087-a2d9d456cce6?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8OHx8U2FsZW50byUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzB8MA&ixlib=rb-4.1.0',
      author: 'Yehuda Weisel',
      authorUrl: 'https://unsplash.com/@lchaiming?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9D9F3,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1611781638782-0d3cae1cd22e?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8N3x8U2FsZW50byUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzB8MA&ixlib=rb-4.1.0',
      author: 'Alejandro Ortiz',
      authorUrl: 'https://unsplash.com/@aljandro?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF737359,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1570197820006-3e46f5ee01bb?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8MXx8U2FsZW50byUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzB8MA&ixlib=rb-4.1.0',
      author: 'Jonny James',
      authorUrl: 'https://unsplash.com/@jonnyjames2?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFA6A6A6,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1613498248726-8922766cebdb?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8M3x8U2FsZW50byUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzB8MA&ixlib=rb-4.1.0',
      author: 'Datingjungle',
      authorUrl: 'https://unsplash.com/@datingjungle?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFC0D9D9,
    ),
  ];

  static const List<Photo> guatapeGallery = <Photo>[
    Photo(
      url: 'https://images.unsplash.com/photo-1525088299396-2417f1366edd?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8NHx8R3VhdGFwZSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzF8MA&ixlib=rb-4.1.0',
      author: 'Milo Miloezger',
      authorUrl: 'https://unsplash.com/@miloezger?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9F3F3,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1775584989108-835121fd7e21?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8NXx8R3VhdGFwZSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzF8MA&ixlib=rb-4.1.0',
      author: 'Ricardo Cifuentes T.',
      authorUrl:
          'https://unsplash.com/@ryckto?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFA6A6A6,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1598028060898-c117093edfcb?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8Nnx8R3VhdGFwZSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzF8MA&ixlib=rb-4.1.0',
      author: 'Jossie Díaz',
      authorUrl: 'https://unsplash.com/@jossiegd?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF595940,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1625398244649-abc29446b6c6?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8OHx8R3VhdGFwZSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzF8MA&ixlib=rb-4.1.0',
      author: 'Get flat.social',
      authorUrl: 'https://unsplash.com/@flatsocial?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9D9F3,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1611148261486-4e315d904232?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8M3x8R3VhdGFwZSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzF8MA&ixlib=rb-4.1.0',
      author: 'Mike Swigunski',
      authorUrl: 'https://unsplash.com/@mike_swigunski?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFC0D9D9,
    ),
  ];

  static const List<Photo> tayronaGallery = <Photo>[
    Photo(
      url: 'https://images.unsplash.com/photo-1635079552384-dd8adecd8a7c?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8MXx8VGF5cm9uYSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzJ8MA&ixlib=rb-4.1.0',
      author: 'Levi Ari Pronk',
      authorUrl: 'https://unsplash.com/@leviaripronk?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9C0A6,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1663784995938-4e385e61734c?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8NHx8VGF5cm9uYSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzJ8MA&ixlib=rb-4.1.0',
      author: 'Lilibeth Brogna',
      authorUrl:
          'https://unsplash.com/@lilibs?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF73A6C0,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1580670418997-46950c4877df?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8M3x8VGF5cm9uYSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzJ8MA&ixlib=rb-4.1.0',
      author: 'Azzedine Rouichi',
      authorUrl: 'https://unsplash.com/@rouichi?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF0CA6D9,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1532096182988-4a0c8a065ea5?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8OHx8VGF5cm9uYSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzJ8MA&ixlib=rb-4.1.0',
      author: 'Christian Holzinger',
      authorUrl: 'https://unsplash.com/@pixelatelier?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF262626,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1706189422373-c322a9140928?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8OXx8VGF5cm9uYSUyMENvbG9tYmlhfGVufDB8MHx8fDE3OTgwNjcwNzJ8MA&ixlib=rb-4.1.0',
      author: 'Omri D. Cohen',
      authorUrl: 'https://unsplash.com/@omridcohen?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF738CA6,
    ),
  ];

  static const List<Photo> villaDeLeyvaGallery = <Photo>[
    Photo(
      url: 'https://images.unsplash.com/photo-1604074154455-2e5cf522b36c?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8M3x8VmlsbGElMjBkZSUyMExleXZhfGVufDB8MHx8fDE3OTgwNjcwNzN8MA&ixlib=rb-4.1.0',
      author: 'Andrés Melo',
      authorUrl: 'https://unsplash.com/@andresmelo10?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9D9C0,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1603730646974-96e9be8c25bf?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8NHx8VmlsbGElMjBkZSUyMExleXZhfGVufDB8MHx8fDE3OTgwNjcwNzN8MA&ixlib=rb-4.1.0',
      author: 'FERNANDO TRIVIÑO',
      authorUrl: 'https://unsplash.com/@ferchotrivino?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9C0C0,
    ),
    Photo(
      url: 'https://images.unsplash.com/photo-1615936016971-227a40602d84?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8Mnx8VmlsbGElMjBkZSUyMExleXZhfGVufDB8MHx8fDE3OTgwNjcwNzN8MA&ixlib=rb-4.1.0',
      author: 'Paula Prieto',
      authorUrl: 'https://unsplash.com/@paulaprietto_?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFC0C0C0,
    ),
  ];
}
