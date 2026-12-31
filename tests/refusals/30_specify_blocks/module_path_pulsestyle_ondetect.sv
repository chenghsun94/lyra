module Child(input a, output b);
  assign b = a;
  specify
    pulsestyle_ondetect b;
    (a => b) = 3;
  endspecify
endmodule

module Top;
  reg a;
  wire b;
  Child child (a, b);
endmodule
