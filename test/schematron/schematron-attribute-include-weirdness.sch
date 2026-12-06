<?xml version="1.0" encoding="UTF-8"?>
<sch:schema 
	xmlns:sch="http://purl.oclc.org/dsdl/schematron" 
	queryBinding="xslt3"
	schematronEdition="2025"
>
	<sch:let name="gv-features" value="'XML,XSLT,XQuery,Schematron'"/>

	<sch:pattern id="pattern-feature-in-list">
		<sch:rule id="rule-feature-in-list" context="item">
			<sch:assert id="assert-feature-in-list" test="contains( $gv-features, ./text() )">Feature is not in list.</sch:assert>
		</sch:rule>
	</sch:pattern>

</sch:schema>
