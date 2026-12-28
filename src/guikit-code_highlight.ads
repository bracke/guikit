--  Which parts of a line of source text are keywords, comments, text
--  literals and numbers: enough to colour a preview of a file, for the
--  common families of language, told apart by the file's name. It reads one
--  line at a time and knows no grammar: a token is what it looks like.
package Guikit.Code_Highlight is

   --  The families of language told apart.
   type Language is
     (Plain_Text,
      Ada_Code,
      C_Family,
      Python_Code,
      Shell_Code,
      Config_Text,
      Json_Text,
      Markup_Text,
      Markdown_Text,
      Sql_Code,
      Lua_Code,
      Ruby_Code,
      Perl_Code,
      Pascal_Code,
      Haskell_Code,
      Tex_Text,
      Powershell_Code,
      Batch_Text,
      Log_Text);

   --  What a run of a line is. Tag is a name that structures the text: a
   --  markup element, a section or key of a settings file, a heading. Failure
   --  and Caution are a log's words for an error and a warning; its times are
   --  Comment and its words for success Text_Literal.
   type Token_Kind is (Plain, Keyword, Comment, Text_Literal, Number, Tag, Failure, Caution);

   --  What a line leaves open for the next: a block comment, a text literal
   --  that runs over lines, a fenced block of code.
   type Line_State is (Normal, In_Block_Comment, In_Long_Double, In_Long_Single, In_Code_Fence);

   --  The language a file is written in, by its name's extension (or the
   --  whole name, for a Makefile or a rotated log), else by a first line naming an interpreter.
   --
   --  @param File_Name The file's name; a path will do.
   --  @param First_Line The file's first line, or "" when unknown.
   --  @return Its family, or Plain_Text when neither tells.
   function Language_Of (File_Name : String; First_Line : String := "") return Language;

   --  Split a line into runs of one kind each. Visit is called for every
   --  run, in order; the runs are not empty and together are the line.
   --
   --  @param Lang The language the line is in.
   --  @param Line The line, without its line end; UTF-8.
   --  @param State What the line before left open; on return, what this one does.
   --  @param Visit Called with each run.
   --  @param First The run's first index in Line.
   --  @param Last The run's last index in Line.
   --  @param Kind What the run is.
   procedure Classify_Line
     (Lang  : Language;
      Line  : String;
      State : in out Line_State;
      Visit : not null access procedure (First, Last : Positive; Kind : Token_Kind));

end Guikit.Code_Highlight;
