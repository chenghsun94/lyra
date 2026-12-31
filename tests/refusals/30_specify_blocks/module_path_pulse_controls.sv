module Child (
    input a,
    output b
);
  assign b = a;
  specify
    pulsestyle_ondetect b;
    showcancelled b;
    specparam PATHPULSE$ = (1, 2);
    (a => b) = 3;  // refused: this module path form is not yet supported
  endspecify
endmodule

module Top;
  reg a;
  wire b;
  Child child (a, b);
endmodule
