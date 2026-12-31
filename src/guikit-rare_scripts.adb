with Ada.Directories;
with Ada.Environment_Variables;
with Ada.Strings.Unbounded;

with Guikit.Errors;

package body Guikit.Rare_Scripts is

   use Ada.Strings.Unbounded;

   function "+" (Text : String) return Unbounded_String renames To_Unbounded_String;

   type Block is record
      First : Natural;
      Last  : Natural;
      --  The font's file name, without "-Regular.ttf".
      Font  : Unbounded_String;
   end record;

   --  In the order of the code points.
   Blocks : constant array (Block_Number range 1 .. Block_Count) of Block :=
     [(16#780#, 16#7B1#, +"NotoSansThaana"),
      (16#800#, 16#82D#, +"NotoSansSamaritan"),
      (16#840#, 16#85B#, +"NotoSansMandaic"),
      (16#10C7#, 16#10CD#, +"NotoSansGeorgian"),
      (16#10FD#, 16#10FF#, +"NotoSansGeorgian"),
      (16#1408#, 16#1453#, +"NotoSansCanadianAboriginal"),
      (16#14BE#, 16#150F#, +"NotoSansCanadianAboriginal"),
      (16#153F#, 16#167F#, +"NotoSansCanadianAboriginal"),
      (16#16A0#, 16#16F8#, +"NotoSansRunic"),
      (16#1700#, 16#1714#, +"NotoSansTagalog"),
      (16#1720#, 16#1734#, +"NotoSansHanunoo"),
      (16#1740#, 16#1753#, +"NotoSansBuhid"),
      (16#1760#, 16#1773#, +"NotoSansTagbanwa"),
      (16#18B0#, 16#18F5#, +"NotoSansCanadianAboriginal"),
      (16#1950#, 16#1974#, +"NotoSansTaiLe"),
      (16#1980#, 16#19DA#, +"NotoSansNewTaiLue"),
      (16#1C50#, 16#1C7D#, +"NotoSansOlChiki"),
      (16#1C90#, 16#1CBF#, +"NotoSansGeorgian"),
      (16#2C00#, 16#2C5E#, +"NotoSansGlagolitic"),
      (16#2C80#, 16#2CFD#, +"NotoSansCoptic"),
      (16#2D27#, 16#2D2D#, +"NotoSansGeorgian"),
      (16#A000#, 16#A48C#, +"NotoSansYi"),
      (16#A500#, 16#A62B#, +"NotoSansVai"),
      (16#A6A0#, 16#A6F1#, +"NotoSansBamum"),
      (16#A800#, 16#A82C#, +"NotoSansSylotiNagri"),
      (16#A840#, 16#A873#, +"NotoSansPhagsPa"),
      (16#A880#, 16#A8D9#, +"NotoSansSaurashtra"),
      (16#A900#, 16#A92D#, +"NotoSansKayahLi"),
      (16#A930#, 16#A953#, +"NotoSansRejang"),
      (16#AA80#, 16#AADD#, +"NotoSansTaiViet"),
      (16#AAE0#, 16#AAF6#, +"NotoSansMeeteiMayek"),
      (16#ABC0#, 16#ABF9#, +"NotoSansMeeteiMayek"),
      (16#10000#, 16#10133#, +"NotoSansLinearB"),
      (16#10280#, 16#1029C#, +"NotoSansLycian"),
      (16#102A0#, 16#102D0#, +"NotoSansCarian"),
      (16#1031F#, 16#1032F#, +"NotoSansOldItalic"),
      (16#10330#, 16#1034A#, +"NotoSansGothic"),
      (16#10350#, 16#1037A#, +"NotoSansOldPermic"),
      (16#10380#, 16#1039D#, +"NotoSansUgaritic"),
      (16#103A0#, 16#103D5#, +"NotoSansOldPersian"),
      (16#10401#, 16#1044C#, +"NotoSansDeseret"),
      (16#10450#, 16#1047F#, +"NotoSansShavian"),
      (16#10480#, 16#104A9#, +"NotoSansOsmanya"),
      (16#104B0#, 16#104FB#, +"NotoSansOsage"),
      (16#10500#, 16#10527#, +"NotoSansElbasan"),
      (16#10530#, 16#10563#, +"NotoSansCaucasianAlbanian"),
      (16#10600#, 16#10767#, +"NotoSansLinearA"),
      (16#10800#, 16#1083F#, +"NotoSansCypriot"),
      (16#10840#, 16#1085F#, +"NotoSansImperialAramaic"),
      (16#10860#, 16#1087F#, +"NotoSansPalmyrene"),
      (16#10880#, 16#108AF#, +"NotoSansNabataean"),
      (16#108E0#, 16#108FF#, +"NotoSansHatran"),
      (16#10900#, 16#1091B#, +"NotoSansPhoenician"),
      (16#10920#, 16#10939#, +"NotoSansLydian"),
      (16#10980#, 16#109FF#, +"NotoSansMeroitic"),
      (16#10A00#, 16#10A48#, +"NotoSansKharoshthi"),
      (16#10A60#, 16#10A7E#, +"NotoSansOldSouthArabian"),
      (16#10A80#, 16#10A9F#, +"NotoSansOldNorthArabian"),
      (16#10AC0#, 16#10AEF#, +"NotoSansManichaean"),
      (16#10B00#, 16#10B35#, +"NotoSansAvestan"),
      (16#10B40#, 16#10B5F#, +"NotoSansInscriptionalParthian"),
      (16#10B60#, 16#10B7F#, +"NotoSansInscriptionalPahlavi"),
      (16#10B80#, 16#10BAF#, +"NotoSansPsalterPahlavi"),
      (16#10C00#, 16#10C48#, +"NotoSansOldTurkic"),
      (16#10C80#, 16#10CFF#, +"NotoSansOldHungarian"),
      (16#10D00#, 16#10D39#, +"NotoSansHanifiRohingya"),
      (16#10E80#, 16#10EB1#, +"NotoSerifYezidi"),
      (16#10F00#, 16#10F27#, +"NotoSansOldSogdian"),
      (16#10F30#, 16#10F54#, +"NotoSansSogdian"),
      (16#10FE0#, 16#10FF6#, +"NotoSansElymaic"),
      (16#11000#, 16#1107F#, +"NotoSansBrahmi"),
      (16#11080#, 16#110BA#, +"NotoSansKaithi"),
      (16#110D0#, 16#110F9#, +"NotoSansSoraSompeng"),
      (16#11100#, 16#11146#, +"NotoSansChakma"),
      (16#11150#, 16#11176#, +"NotoSansMahajani"),
      (16#11180#, 16#111DC#, +"NotoSansSharada"),
      (16#11200#, 16#1123E#, +"NotoSansKhojki"),
      (16#11280#, 16#112A8#, +"NotoSansMultani"),
      (16#112B0#, 16#112F9#, +"NotoSansKhudawadi"),
      (16#11300#, 16#11374#, +"NotoSansGrantha"),
      (16#11400#, 16#11461#, +"NotoSansNewa"),
      (16#11480#, 16#114D9#, +"NotoSansTirhuta"),
      (16#11580#, 16#115DD#, +"NotoSansSiddham"),
      (16#11600#, 16#11659#, +"NotoSansModi"),
      (16#11680#, 16#116C9#, +"NotoSansTakri"),
      (16#11700#, 16#1173B#, +"NotoSerifAhom"),
      (16#11800#, 16#1183A#, +"NotoSerifDogra"),
      (16#118A0#, 16#118FF#, +"NotoSansWarangCiti"),
      (16#11A00#, 16#11A47#, +"NotoSansZanabazarSquare"),
      (16#11A50#, 16#11A9D#, +"NotoSansSoyombo"),
      (16#11AC0#, 16#11AF8#, +"NotoSansPauCinHau"),
      (16#11C00#, 16#11C6C#, +"NotoSansBhaiksuki"),
      (16#11C72#, 16#11CB6#, +"NotoSansMarchen"),
      (16#11D00#, 16#11D59#, +"NotoSansMasaramGondi"),
      (16#11D60#, 16#11DA9#, +"NotoSansGunjalaGondi"),
      (16#12000#, 16#12399#, +"NotoSansCuneiform"),
      (16#12400#, 16#12543#, +"NotoSansCuneiform"),
      (16#13000#, 16#1342E#, +"NotoSansEgyptianHieroglyphs"),
      (16#14400#, 16#14646#, +"NotoSansAnatolianHieroglyphs"),
      (16#16800#, 16#16A38#, +"NotoSansBamum"),
      (16#16A40#, 16#16A69#, +"NotoSansMro"),
      (16#16AD0#, 16#16AF4#, +"NotoSansBassaVah"),
      (16#16B00#, 16#16B8F#, +"NotoSansPahawhHmong"),
      (16#16E40#, 16#16E96#, +"NotoSansMedefaidrin"),
      (16#16F00#, 16#16F9F#, +"NotoSansMiao"),
      (16#17000#, 16#18AF2#, +"NotoSerifTangut"),
      (16#16FE1#, 16#16FE1#, +"NotoSansNushu"),
      (16#1B170#, 16#1B2FB#, +"NotoSansNushu"),
      (16#1BC00#, 16#1BC9E#, +"NotoSansDuployan"),
      (16#1E000#, 16#1E02A#, +"NotoSansGlagolitic"),
      (16#1E100#, 16#1E14E#, +"NotoSerifNyiakengPuachueHmong"),
      (16#1E2C0#, 16#1E2F9#, +"NotoSansWancho"),
      (16#1E800#, 16#1E8D6#, +"NotoSansMendeKikakui"),
      (16#1E900#, 16#1E959#, +"NotoSansAdlam"),
      (16#1EC71#, 16#1ECB4#, +"NotoSansIndicSiyaqNumbers")];

   --  Where a host's Noto fonts are; Windows' are in its own fonts folder.
   Folders : constant array (Positive range <>) of Unbounded_String :=
     [+"/usr/share/fonts/truetype/noto/",
      +"/usr/share/fonts/noto/",
      +"/usr/share/fonts/google-noto/",
      +"/usr/local/share/fonts/",
      +"/System/Library/Fonts/Supplemental/",
      +"/Library/Fonts/"];

   function Block_Of (Codepoint : Natural) return Block_Number is
      Low  : Block_Number := 1;
      High : Block_Number := Block_Count;
   begin
      if Codepoint < Blocks (1).First then
         return No_Block;
      end if;
      while Low < High loop
         declare
            Middle : constant Block_Number := Low + (High - Low + 1) / 2;
         begin
            if Blocks (Middle).First <= Codepoint then
               Low := Middle;
            else
               High := Middle - 1;
            end if;
         end;
      end loop;
      return (if Codepoint <= Blocks (Low).Last then Low else No_Block);
   end Block_Of;

   function Font_Path (Block : Block_Number) return String is

      function Exists (Path : String) return Boolean is
      begin
         return Ada.Directories.Exists (Path);
      exception
         when Swallowed : others =>
            --  A name the host cannot look for is not a font there is.
            Guikit.Errors.Note (Swallowed, "Guikit.Rare_Scripts");
            return False;
      end Exists;

   begin
      if Block = No_Block then
         return "";
      end if;
      for Folder of Folders loop
         declare
            Path : constant String := To_String (Folder & Blocks (Block).Font & "-Regular.ttf");
         begin
            if Exists (Path) then
               return Path;
            end if;
         end;
      end loop;
      if Ada.Environment_Variables.Exists ("WINDIR") then
         declare
            --  Thaana's font on Windows, and the one of the ancient scripts.
            Path : constant String :=
              Ada.Environment_Variables.Value ("WINDIR") & "\Fonts\"
              & (if Blocks (Block).First = 16#780# then "mvboli.ttf" else "seguihis.ttf");
         begin
            if Exists (Path) then
               return Path;
            end if;
         end;
      end if;
      return "";
   end Font_Path;

end Guikit.Rare_Scripts;
